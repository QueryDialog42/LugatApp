import Gio from 'gi://Gio';
import GLib from 'gi://GLib';
import St from 'gi://St';

import * as Main from 'resource:///org/gnome/shell/ui/main.js';
import * as PanelMenu from 'resource:///org/gnome/shell/ui/panelMenu.js';
import {Extension} from 'resource:///org/gnome/shell/extensions/extension.js';

import {HelperClient} from './helper.js';
import {LugatPanel} from './ui.js';

const SETTINGS_DIR = GLib.build_filenamev([GLib.get_user_config_dir(), 'lugat']);
const SETTINGS_FILE = GLib.build_filenamev([SETTINGS_DIR, 'gnome-extension.json']);

function readSettings() {
    try {
        const [, bytes] = GLib.file_get_contents(SETTINGS_FILE);
        return JSON.parse(new TextDecoder().decode(bytes));
    } catch (e) {
        return {};
    }
}

function writeSettings(settings) {
    try {
        GLib.mkdir_with_parents(SETTINGS_DIR, 0o755);
        GLib.file_set_contents(SETTINGS_FILE, JSON.stringify(settings));
    } catch (e) {
        logError(e, 'Lügât settings');
    }
}

function systemPrefersDark() {
    const settings = new Gio.Settings({schema_id: 'org.gnome.desktop.interface'});
    return settings.get_string('color-scheme') === 'prefer-dark';
}

/**
 * A top panel icon whose popup holds the Lügât dictionary: search, Çeviri,
 * licenses and a dark mode switch, answered offline by the bundled helper.
 */
export default class LugatExtension extends Extension {
    enable() {
        this._settings = readSettings();
        this._helper = new HelperClient(this.path);
        this._button = new PanelMenu.Button(0.5, 'Lügât');
        this._button.add_child(new St.Icon({
            gicon: Gio.icon_new_for_string(`${this.path}/icon.png`),
            style_class: 'system-status-icon',
        }));
        this._button.menu.actor.add_style_class_name('lugat-menu');
        const dark = this._settings.darkMode ?? systemPrefersDark();
        this._panel = new LugatPanel({
            helper: this._helper,
            path: this.path,
            version: this.metadata['version-name'] ?? '',
            dark,
            onDarkChanged: value => {
                this._settings.darkMode = value;
                writeSettings(this._settings);
                this._styleMenu(value);
            },
            openUrl: url => {
                this._button.menu.close();
                Gio.AppInfo.launch_default_for_uri(url, null);
            },
        });
        this._styleMenu(dark);
        this._button.menu.box.add_child(this._panel.actor);
        this._button.menu.connect('open-state-changed', (_menu, open) => {
            if (open)
                this._panel.focusInput();
        });
        Main.panel.addToStatusArea(this.uuid, this._button);
    }

    disable() {
        this._button.destroy();
        this._button = null;
        this._panel = null;
        this._helper.destroy();
        this._helper = null;
        this._settings = null;
    }

    _styleMenu(dark) {
        const actor = this._button.menu.actor;
        actor.remove_style_class_name(dark ? 'lugat-menu-light' : 'lugat-menu-dark');
        actor.add_style_class_name(dark ? 'lugat-menu-dark' : 'lugat-menu-light');
    }
}
