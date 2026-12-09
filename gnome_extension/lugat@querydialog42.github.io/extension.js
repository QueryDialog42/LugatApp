// SPDX-License-Identifier: GPL-3.0-or-later

import Gio from 'gi://Gio';
import St from 'gi://St';

import * as Main from 'resource:///org/gnome/shell/ui/main.js';
import * as PanelMenu from 'resource:///org/gnome/shell/ui/panelMenu.js';
import {Extension} from 'resource:///org/gnome/shell/extensions/extension.js';

import {OttomanFonts} from './fonts.js';
import {HelperClient, INSTALL_DIR} from './helper.js';
import {HelperInstaller} from './installer.js';
import {LugatPanel} from './ui.js';

function systemPrefersDark() {
    const settings = new Gio.Settings({schema_id: 'org.gnome.desktop.interface'});
    return settings.get_string('color-scheme') === 'prefer-dark';
}

/**
 * A top panel icon whose popup holds the Lügât dictionary: search, Çeviri,
 * licenses with a dark mode switch and the Ottoman font choice, answered
 * offline by the helper. Until the helper is installed, the popup offers to
 * download and install it.
 */
export default class LugatExtension extends Extension {
    enable() {
        this._settings = this.getSettings();
        this._helper = new HelperClient(this.path);
        this._installer = new HelperInstaller();
        this._button = new PanelMenu.Button(0.5, 'Lügât');
        this._button.add_child(new St.Icon({
            gicon: Gio.icon_new_for_string(`${this.path}/icon.png`),
            style_class: 'system-status-icon',
        }));
        this._button.menu.actor.add_style_class_name('lugat-menu');
        const scheme = this._settings.get_string('color-scheme');
        const dark = scheme === 'system' ? systemPrefersDark() : scheme === 'dark';
        const fontMap = this._button.get_pango_context().get_font_map();
        this._panel = new LugatPanel({
            helper: this._helper,
            installer: this._installer,
            fonts: new OttomanFonts([this.path, INSTALL_DIR], fontMap),
            path: this.path,
            version: this.metadata['version-name'] ?? '',
            dark,
            onDarkChanged: value => {
                this._settings.set_string('color-scheme', value ? 'dark' : 'light');
                this._styleMenu(value);
            },
            ottomanFont: this._settings.get_string('ottoman-font'),
            onOttomanFontChanged: id => this._settings.set_string('ottoman-font', id),
            openUrl: url => {
                this._button.menu.close();
                Gio.AppInfo.launch_default_for_uri(url, null);
            },
        });
        this._styleMenu(dark);
        this._button.menu.box.add_child(this._panel.actor);
        this._openStateId = this._button.menu.connect('open-state-changed', (_menu, open) => {
            if (open) {
                this._panel.refreshFonts();
                this._panel.focusInput();
            }
        });
        Main.panel.addToStatusArea(this.uuid, this._button);
    }

    disable() {
        this._button.menu.disconnect(this._openStateId);
        this._openStateId = 0;
        this._button.destroy();
        this._button = null;
        this._panel = null;
        this._installer.destroy();
        this._installer = null;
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
