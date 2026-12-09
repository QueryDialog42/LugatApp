// SPDX-License-Identifier: GPL-3.0-or-later

import Gio from 'gi://Gio';
import GLib from 'gi://GLib';
import Soup from 'gi://Soup?version=3.0';

/** The release asset that holds the helper, the DB and the fonts. */
export const HELPER_ARCHIVE = 'lugat-helper-linux-x64.tar.gz';

/** Where [HelperInstaller] downloads [HELPER_ARCHIVE] from. */
export const HELPER_URL =
    `https://github.com/QueryDialog42/LugatApp/releases/latest/download/${HELPER_ARCHIVE}`;

const CHUNK_BYTES = 64 * 1024;

function call(start, finish) {
    return new Promise((resolve, reject) => {
        start((source, res) => {
            try {
                resolve(finish(source, res));
            } catch (e) {
                reject(e);
            }
        });
    });
}

async function run(argv, cancellable, failure = null) {
    const proc = Gio.Subprocess.new(argv,
        Gio.SubprocessFlags.STDOUT_SILENCE | Gio.SubprocessFlags.STDERR_PIPE);
    const [, , stderr] = await call(
        cb => proc.communicate_utf8_async(null, cancellable, cb),
        (p, res) => p.communicate_utf8_finish(res));
    if (!proc.get_successful()) {
        const message = (stderr ?? '').trim().split('\n').pop();
        throw new Error(failure ?? (message || `${argv[0]} çalışmadı`));
    }
}

async function writeAll(output, bytes, cancellable) {
    let rest = bytes;
    while (rest.get_size() > 0) {
        const written = await call(
            cb => output.write_bytes_async(rest, GLib.PRIORITY_DEFAULT, cancellable, cb),
            (s, res) => s.write_bytes_finish(res));
        rest = GLib.Bytes.new_from_bytes(rest, written, rest.get_size() - written);
    }
}

/**
 * Downloads [HELPER_ARCHIVE] from [url] (the GitHub releases page by
 * default) and installs it
 * with the `install.sh` inside it, only when [start] is called after the
 * user taps the install button. This is the extension's only network call.
 * [state] is `{phase, progress, error}`: phase `idle`, `downloading`
 * (progress 0..1, or null without a known size), `installing`, `done` or
 * `failed` (error is the message).
 */
export class HelperInstaller {
    constructor(url = HELPER_URL) {
        this._url = url;
        this.state = {phase: 'idle', progress: null, error: null};
        this._listeners = new Set();
        this._cancellable = null;
        this._session = null;
    }

    /** Calls [listener] with the state after each change; returns a remover. */
    onChanged(listener) {
        this._listeners.add(listener);
        return () => this._listeners.delete(listener);
    }

    /** Whether a download or install is running. */
    get busy() {
        return this.state.phase === 'downloading' || this.state.phase === 'installing';
    }

    /** Starts the download and install unless one is running. */
    start() {
        if (this.busy)
            return;
        this._cancellable = new Gio.Cancellable();
        this._install(this._cancellable).catch(e => {
            if (!e.matches?.(Gio.IOErrorEnum, Gio.IOErrorEnum.CANCELLED))
                this._set({phase: 'failed', progress: null, error: e.message});
        });
    }

    /** Stops a running download or install. */
    destroy() {
        this._cancellable?.cancel();
        this._cancellable = null;
        this._session?.abort();
        this._session = null;
        this._listeners.clear();
    }

    _set(state) {
        this.state = state;
        for (const listener of this._listeners)
            listener(state);
    }

    async _install(cancellable) {
        const dir = GLib.build_filenamev([GLib.get_user_cache_dir(), 'lugat', 'download']);
        await run(['rm', '-rf', dir], cancellable);
        GLib.mkdir_with_parents(dir, 0o700);
        try {
            const archive = GLib.build_filenamev([dir, HELPER_ARCHIVE]);
            await this._download(archive, cancellable);
            this._set({phase: 'installing', progress: null, error: null});
            await run(['tar', 'xzf', archive, '-C', dir], cancellable, 'İndirilen dosya açılamadı');
            await run(['sh', GLib.build_filenamev([dir, 'lugat-helper', 'install.sh'])], cancellable);
            this._set({phase: 'done', progress: null, error: null});
        } finally {
            await run(['rm', '-rf', dir], null).catch(() => {});
        }
    }

    async _download(path, cancellable) {
        this._set({phase: 'downloading', progress: 0, error: null});
        this._session = new Soup.Session({user_agent: 'lugat-gnome-extension', timeout: 60});
        const message = Soup.Message.new('GET', this._url);
        const input = await call(
            cb => this._session.send_async(message, GLib.PRIORITY_DEFAULT, cancellable, cb),
            (s, res) => s.send_finish(res));
        if (message.get_status() !== Soup.Status.OK)
            throw new Error(`İndirilemedi (HTTP ${message.get_status()})`);
        const total = message.get_response_headers().get_content_length();
        const output = Gio.File.new_for_path(path).replace(null, false, Gio.FileCreateFlags.NONE, cancellable);
        let received = 0;
        let shown = -1;
        try {
            for (;;) {
                const bytes = await call(
                    cb => input.read_bytes_async(CHUNK_BYTES, GLib.PRIORITY_DEFAULT, cancellable, cb),
                    (s, res) => s.read_bytes_finish(res));
                const size = bytes.get_size();
                if (size === 0)
                    break;
                await writeAll(output, bytes, cancellable);
                received += size;
                const percent = total > 0 ? Math.floor(received * 100 / total) : null;
                if (percent !== shown) {
                    shown = percent;
                    this._set({phase: 'downloading', progress: percent === null ? null : percent / 100, error: null});
                }
            }
        } finally {
            output.close(null);
            input.close(null);
        }
        if (total > 0 && received !== total)
            throw new Error('İndirme yarıda kaldı');
    }
}
