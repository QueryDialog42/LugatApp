// SPDX-License-Identifier: GPL-3.0-or-later

import Gio from 'gi://Gio';
import GLib from 'gi://GLib';

const BUS_NAME = 'io.github.querydialog42.Lugat';
const OBJECT_PATH = '/io/github/querydialog42/Lugat';
const INTERFACE = 'io.github.querydialog42.Lugat';

/** The `error` of an answer when the helper is not installed. */
export const HELPER_MISSING = 'missing';

/** Where the helper package is installed, with the dictionary and the fonts. */
export const INSTALL_DIR = GLib.build_filenamev([GLib.get_user_data_dir(), 'lugat']);

/**
 * Calls the dictionary service on the session bus. The bus starts the
 * service on the first call, and the service exits by itself when idle.
 */
export class HelperClient {
    constructor() {
        this._pending = new Map();
    }

    /**
     * Calls [method] (`Search` or `Translate`) with [text] and passes the
     * answer to [callback], or `{error}` if the call failed. A new call
     * cancels an unanswered one of the same method, whose callback is then
     * never called.
     */
    request(method, text, callback) {
        this._pending.get(method)?.cancel();
        const cancellable = new Gio.Cancellable();
        this._pending.set(method, cancellable);
        Gio.DBus.session.call(
            BUS_NAME, OBJECT_PATH, INTERFACE, method,
            new GLib.Variant('(s)', [text]), new GLib.VariantType('(s)'),
            Gio.DBusCallFlags.NONE, -1, cancellable,
            (connection, result) => {
                if (cancellable.is_cancelled())
                    return;
                this._pending.delete(method);
                callback(readAnswer(connection, result));
            });
    }

    /** Cancels the unanswered calls. */
    destroy() {
        for (const cancellable of this._pending.values())
            cancellable.cancel();
        this._pending.clear();
    }
}

function readAnswer(connection, result) {
    let reply;
    try {
        reply = connection.call_finish(result);
    } catch (e) {
        if (e.matches(Gio.DBusError, Gio.DBusError.SERVICE_UNKNOWN))
            return {error: HELPER_MISSING};
        Gio.DBusError.strip_remote_error(e);
        return {error: e.message};
    }
    const [json] = reply.deepUnpack();
    return JSON.parse(json);
}
