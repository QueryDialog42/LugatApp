// SPDX-License-Identifier: GPL-3.0-or-later

import GLib from 'gi://GLib';

/**
 * The id of the default Ottoman font: DejaVu Sans, which drew Ottoman text
 * in the extension before the font choice existed. The stylesheet names it.
 */
export const DEFAULT_FONT = 'dejavu';

/**
 * The Ottoman fonts: DejaVu Sans, then those of the phone app's scripts
 * dialog, in its order. `paths` are relative to the `fonts/` folder that the
 * helper package installs; the first one is the regular face.
 */
export const OTTOMAN_FONTS = [
    {id: 'dejavu', script: 'Nesih', name: 'DejaVu Sans', family: 'DejaVu Sans',
        paths: ['dejavu_sans/DejaVuSans.ttf', 'dejavu_sans/DejaVuSans-Bold.ttf']},
    {id: 'naskh', script: 'Nesih', name: 'Noto Naskh Arabic', family: 'Noto Naskh Arabic',
        paths: ['noto_naskh_arabic/NotoNaskhArabic-VariableFont_wght.ttf']},
    {id: 'amiri', script: 'Nesih', name: 'Amiri', family: 'Amiri',
        paths: ['amiri/Amiri-Regular.ttf']},
    {id: 'ruqaa', script: "Rık'a", name: 'Aref Ruqaa', family: 'Aref Ruqaa',
        paths: ['aref_ruqaa/ArefRuqaa-Regular.ttf']},
    {id: 'nastaliq', script: "Ta'lik", name: 'Noto Nastaliq Urdu', family: 'Noto Nastaliq Urdu',
        paths: ['noto_nastaliq_urdu/NotoNastaliqUrdu-VariableFont_wght.ttf']},
    {id: 'thuluth', script: 'Sülüs', name: 'Lugat Sülüs', family: 'Lugat Sulus',
        paths: ['lugat_sulus/LugatSulus-Regular.ttf']},
];

const FALLBACK_FAMILIES = 'Noto Naskh Arabic, Amiri, serif';

/**
 * Finds the Ottoman fonts in the `fonts/` folder of the first of [dirs] that
 * has them and registers them with [fontMap] only, so that they are used
 * inside GNOME Shell without being installed for other programs.
 */
export class OttomanFonts {
    constructor(dirs, fontMap) {
        this._dirs = dirs;
        this._fontMap = fontMap;
        this._registered = new Set();
    }

    /** The font with [id], or the default one for an unknown id. */
    static find(id) {
        return OTTOMAN_FONTS.find(f => f.id === id) ?? OTTOMAN_FONTS[0];
    }

    /** Whether the regular face of the font [id] is on disk. */
    isInstalled(id) {
        return this._files(id).length > 0;
    }

    /** Whether the font [id] has been registered by [ensure]. */
    isRegistered(id) {
        return this._registered.has(id);
    }

    /**
     * Registers every face of the font [id] once; returns whether its
     * regular face can be used.
     */
    ensure(id) {
        if (this._registered.has(id))
            return true;
        const files = this._files(id);
        if (files.length === 0 || typeof this._fontMap?.add_font_file !== 'function')
            return false;
        for (const [i, file] of files.entries()) {
            try {
                this._fontMap.add_font_file(file);
            } catch (e) {
                logError(e, `Lügât font ${file}`);
                if (i === 0)
                    return false;
            }
        }
        this._registered.add(id);
        return true;
    }

    /**
     * A CSS `font-family` value with [id] first and Naskh as fallback. The
     * names are unquoted: St accepts a quoted name only as the first one.
     */
    cssFamily(id) {
        return `${OttomanFonts.find(id).family}, ${FALLBACK_FAMILIES}`;
    }

    /** The files of the font [id] in the first dir that has its regular face. */
    _files(id) {
        const font = OTTOMAN_FONTS.find(f => f.id === id);
        if (!font)
            return [];
        for (const dir of this._dirs) {
            const files = font.paths.map(p => GLib.build_filenamev([dir, 'fonts', ...p.split('/')]));
            if (GLib.file_test(files[0], GLib.FileTest.IS_REGULAR))
                return files.filter(f => GLib.file_test(f, GLib.FileTest.IS_REGULAR));
        }
        return [];
    }
}
