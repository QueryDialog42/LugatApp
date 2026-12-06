import Gio from 'gi://Gio';
import GLib from 'gi://GLib';

const RETRY_MIN_MS = 500;
const RETRY_MAX_MS = 30000;

/**
 * Talks to the bundled `lugat_helper` over JSON lines. The process starts on
 * the first request and restarts after it exits; after an exit before it was
 * ready, it waits 0.5 s, then twice as long after each further one, up to
 * 30 s. For each op only the newest request is answered; older answers are
 * dropped.
 */
export class HelperClient {
    constructor(dir) {
        this._argv = [`${dir}/helper/bin/lugat_helper`, '--db', `${dir}/lugat.db`];
        this._proc = null;
        this._stdin = null;
        this._stdout = null;
        this._cancellable = null;
        this._ready = false;
        this._queue = [];
        this._writes = [];
        this._writing = false;
        this._nextId = 1;
        this._latest = new Map();
        this._callbacks = new Map();
        this._failures = 0;
        this._retryAt = 0;
    }

    /** Sends `{op, ...params}` and calls `callback(answer)` unless outdated. */
    request(op, params, callback) {
        if (!this._proc && GLib.get_monotonic_time() < this._retryAt) {
            callback({error: 'Sözlük kapandı'});
            return;
        }
        const id = this._nextId++;
        this._latest.set(op, id);
        this._callbacks.set(id, {op, callback});
        const line = `${JSON.stringify({id, op, ...params})}\n`;
        if (!this._proc)
            this._start();
        if (this._ready)
            this._write(line);
        else
            this._queue.push(line);
    }

    destroy() {
        this._cancellable?.cancel();
        this._proc?.force_exit();
        this._proc = null;
        this._callbacks.clear();
        this._queue = [];
    }

    _start() {
        this._ready = false;
        this._writes = [];
        this._writing = false;
        this._cancellable = new Gio.Cancellable();
        try {
            this._proc = Gio.Subprocess.new(this._argv,
                Gio.SubprocessFlags.STDIN_PIPE | Gio.SubprocessFlags.STDOUT_PIPE);
        } catch (e) {
            this._proc = null;
            this._backOff();
            this._fail(`Sözlük açılamadı: ${e.message}`);
            return;
        }
        const proc = this._proc;
        this._stdin = proc.get_stdin_pipe();
        this._stdout = new Gio.DataInputStream({
            base_stream: proc.get_stdout_pipe(),
            close_base_stream: true,
        });
        this._readLine(proc);
        proc.wait_async(null, () => {
            if (this._proc !== proc)
                return;
            if (!this._ready)
                this._backOff();
            this._proc = null;
            this._ready = false;
            this._fail('Sözlük kapandı');
        });
    }

    _backOff() {
        const delay = Math.min(RETRY_MAX_MS, RETRY_MIN_MS * 2 ** this._failures);
        this._failures++;
        this._retryAt = GLib.get_monotonic_time() + delay * 1000;
    }

    _readLine(proc) {
        this._stdout.read_line_async(GLib.PRIORITY_DEFAULT, this._cancellable, (stream, res) => {
            let line;
            try {
                [line] = stream.read_line_finish_utf8(res);
            } catch (e) {
                return;
            }
            if (line === null || this._proc !== proc)
                return;
            this._onLine(line);
            this._readLine(proc);
        });
    }

    _onLine(line) {
        let answer;
        try {
            answer = JSON.parse(line);
        } catch (e) {
            return;
        }
        if (answer.ready) {
            this._ready = true;
            this._failures = 0;
            this._retryAt = 0;
            for (const queued of this._queue)
                this._write(queued);
            this._queue = [];
            return;
        }
        const pending = this._callbacks.get(answer.id);
        if (!pending)
            return;
        this._callbacks.delete(answer.id);
        if (this._latest.get(pending.op) === answer.id)
            pending.callback(answer);
    }

    _write(line) {
        this._writes.push(line);
        if (!this._writing)
            this._flush();
    }

    _flush() {
        const line = this._writes.shift();
        if (line === undefined || !this._stdin) {
            this._writing = false;
            return;
        }
        this._writing = true;
        const stdin = this._stdin;
        const bytes = new TextEncoder().encode(line);
        stdin.write_all_async(bytes, GLib.PRIORITY_DEFAULT, this._cancellable, (stream, res) => {
            try {
                stream.write_all_finish(res);
            } catch (e) {
                if (!e.matches(Gio.IOErrorEnum, Gio.IOErrorEnum.CANCELLED))
                    logError(e, 'Lügât helper write');
            }
            if (this._stdin === stdin)
                this._flush();
        });
    }

    _fail(message) {
        const pending = [...this._callbacks.entries()];
        this._callbacks.clear();
        this._queue = [];
        for (const [id, {op, callback}] of pending) {
            if (this._latest.get(op) === id)
                callback({error: message});
        }
    }
}
