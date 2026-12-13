// SPDX-License-Identifier: GPL-3.0-or-later

import Clutter from 'gi://Clutter';
import Gio from 'gi://Gio';
import GLib from 'gi://GLib';
import Pango from 'gi://Pango';
import St from 'gi://St';

import {Spinner} from 'resource:///org/gnome/shell/ui/animation.js';
import * as PopupMenu from 'resource:///org/gnome/shell/ui/popupMenu.js';

import {OTTOMAN_FONTS, OttomanFonts} from './fonts.js';
import {HELPER_MISSING} from './helper.js';
import {HELPER_ARCHIVE} from './installer.js';

const SEARCH_PROMPTS = [
    'Kelime ara\n(kalem, klm, قلم)',
    'Kelimenin Osmanlıca imlâsını öğrenin',
    'Kök hecelerle aratma yapabilirsiniz\n(klm, mlk, ktab)',
    'Osmanlıca yazın, Latin sonucu görün',
    'Eklerle beraber yazabilirsiniz\n(kalem-ler-im)',
    'Hızlı, ücretsiz, çevrimdışı',
];

const TRANSLATE_PROMPTS = [
    'Osmanlıca ya da Latin harfli bir cümle yazın\n(Kitabı buraya bırakmıştım)',
    'Cümleyi olduğu gibi yazın',
    'Osmanlıca veya Latin yazabilirsiniz',
    'Hızlı, ücretsiz, çevrimdışı',
];

const PROMPT_INTERVAL_MS = 5000;
const RLM = '\u200F';
const KAF_I_NUNI = '\u06AD';
const NASTALIQ = 'nastaliq';
const RUQAA = 'ruqaa';
const THULUTH = 'thuluth';
const TRANSLATE_LEAD = '   ';
const PROMPT_FADE_MS = 500;
const LIVE_MIN_LENGTH = 2;
const TRANSLATE_DELAY_MS = 300;
/** Most characters per page; the helper refuses longer texts. */
const MAX_LENGTH = {search: 100, translate: 500};
const TOAST_MS = 2000;
const LONG_PRESS_MS = 500;
const SITE_URL = 'https://lugathome.pages.dev';
const SITE_LABEL = 'lugathome.pages.dev';
const RELEASES_URL = 'https://github.com/QueryDialog42/LugatApp/releases/latest';
const FONT_SAMPLE = 'لغات';

const PALETTE = {
    light: {primary: '#4B3621', error: '#BA1A1A'},
    dark: {primary: '#C4A68A', error: '#FFB4AB'},
};

const ARABIC_SCRIPT = /[؀-ۿݐ-ݿࢠ-ࣿﭐ-﷿ﹰ-﻿]/;

function vbox(styleClass = '', props = {}) {
    return new St.BoxLayout({
        orientation: Clutter.Orientation.VERTICAL,
        style_class: styleClass,
        x_expand: true,
        ...props,
    });
}

function hbox(styleClass = '', props = {}) {
    return new St.BoxLayout({style_class: styleClass, x_expand: true, ...props});
}

function label(text, styleClass, {rtl = false, center = false} = {}) {
    const l = new St.Label({
        text: rtl ? RLM + text : text,
        style_class: rtl ? `${styleClass} lugat-rtl` : styleClass,
        x_expand: true,
    });
    if (rtl)
        l.set_text_direction(Clutter.TextDirection.RTL);
    if (center)
        l.x_align = Clutter.ActorAlign.CENTER;
    const t = l.clutter_text;
    t.line_wrap = true;
    t.line_wrap_mode = Pango.WrapMode.WORD_CHAR;
    t.ellipsize = Pango.EllipsizeMode.NONE;
    if (center && !rtl)
        t.line_alignment = Pango.Alignment.CENTER;
    return l;
}

/** [icon] is a themed icon name or a [Gio.Icon]. */
function iconButton(icon, accessibleName, onClick) {
    const iconProps = typeof icon === 'string' ? {icon_name: icon} : {gicon: icon};
    const button = new St.Button({
        style_class: 'lugat-icon-button',
        can_focus: true,
        accessible_name: accessibleName,
        child: new St.Icon({...iconProps, style_class: 'lugat-icon'}),
    });
    button.connect('clicked', onClick);
    return button;
}

function escape(text) {
    return GLib.markup_escape_text(text, -1);
}

/**
 * Calls `onClick(stageX, stageY)` on a short press of [actor] and
 * `onLongPress()` when the press lasts [LONG_PRESS_MS].
 */
function addPressHandlers(actor, onClick, onLongPress) {
    let timer = 0;
    actor.reactive = true;
    actor.connect('button-press-event', () => {
        if (timer)
            GLib.source_remove(timer);
        timer = GLib.timeout_add(GLib.PRIORITY_DEFAULT, LONG_PRESS_MS, () => {
            timer = 0;
            onLongPress();
            return GLib.SOURCE_REMOVE;
        });
        return Clutter.EVENT_STOP;
    });
    actor.connect('button-release-event', (_actor, event) => {
        if (!timer)
            return Clutter.EVENT_STOP;
        GLib.source_remove(timer);
        timer = 0;
        const [x, y] = event.get_coords();
        onClick(x, y);
        return Clutter.EVENT_STOP;
    });
    actor.connect('destroy', () => {
        if (timer)
            GLib.source_remove(timer);
        timer = 0;
    });
}

/**
 * The popup's content: the search, Çeviri and license pages of the phone
 * app, drawn with St and fed by the helper. Ottoman text is drawn in the
 * font chosen on the license page.
 */
export class LugatPanel {
    constructor({helper, installer, fonts, path, version, dark, onDarkChanged, ottomanFont, onOttomanFontChanged, openUrl}) {
        this._helper = helper;
        this._installer = installer;
        this._installLabel = null;
        this._installSpinner = null;
        this._installButton = null;
        this._pendingToast = null;
        this._fonts = fonts;
        this._ottomanFont = OttomanFonts.find(ottomanFont).id;
        this._onOttomanFontChanged = onOttomanFontChanged;
        this._path = path;
        this._version = version;
        this._dark = dark;
        this._onDarkChanged = onDarkChanged;
        this._openUrl = openUrl;
        this._page = 'search';
        this._texts = {search: '', translate: ''};
        this._searchAnswer = null;
        this._translateAnswer = null;
        this._chosen = new Map();
        this._translateTimer = 0;
        this._promptTimer = 0;
        this._toastTimer = 0;

        this.actor = vbox('lugat-root', {x_expand: false});
        this._buildAppBar();
        this._buildBody();
        this._buildInput();
        this.setDark(dark);
        this._applyFontClass();
        this._showPage('search');
        const removeInstallListener = installer.onChanged(state => this._onInstallChanged(state));
        const mappedId = this.actor.connect('notify::mapped', () => {
            if (!this.actor.mapped) {
                this._stopPromptTimer();
                return;
            }
            if (this._prompt.visible)
                this._startPromptTimer();
            if (this._pendingToast) {
                this._toastMessage(this._pendingToast);
                this._pendingToast = null;
            }
        });
        this.actor.connect('destroy', () => {
            this.actor.disconnect(mappedId);
            this._clearTimers();
            removeInstallListener();
        });
    }

    /** Applies the light or dark colors. */
    setDark(dark) {
        this._dark = dark;
        this.actor.remove_style_class_name(dark ? 'lugat-light' : 'lugat-dark');
        this.actor.add_style_class_name(dark ? 'lugat-dark' : 'lugat-light');
        if (this._page === 'licenses' && this._darkSwitch)
            this._darkSwitch.state = dark;
        if (this._page === 'translate' && this._translateAnswer)
            this._renderTranslate();
    }

    /**
     * Registers the chosen Ottoman font if it was installed after the popup
     * was built, and redraws the license page, whose font list may change.
     */
    refreshFonts() {
        const newlyRegistered = !this._fonts.isRegistered(this._ottomanFont) &&
            this._fonts.ensure(this._ottomanFont);
        this._applyFontClass();
        if (this._page === 'licenses')
            this._renderLicenses();
        else if (newlyRegistered && this._page === 'search')
            this._renderSearch();
        else if (newlyRegistered && this._page === 'translate')
            this._renderTranslate();
    }

    /** Puts the keyboard focus in the input of the current page. */
    focusInput() {
        if (this._page !== 'licenses')
            global.stage.set_key_focus(this._entry.clutter_text);
    }

    /**
     * The inline style that draws Ottoman text in the chosen font; empty,
     * so the stylesheet's DejaVu Sans applies, while the font is missing.
     */
    _ottomanStyle() {
        const id = this._ottomanFont;
        if (!this._fonts.ensure(id))
            return '';
        return `font-family: ${this._fonts.cssFamily(id)};`;
    }

    /**
     * The text put before Ottoman text: three spaces in Ta'lik, whose first kef
     * stroke reaches past the start of the line and would be cut off.
     */
    _ottomanLead(id = this._ottomanFont) {
        return id === NASTALIQ && this._fonts.ensure(id) ? '   ' : '';
    }

    _ottomanLabel(text, styleClass) {
        const l = label(this._ottomanLead() + text, styleClass, {rtl: true});
        l.style = this._ottomanStyle();
        return l;
    }

    /**
     * Marks the popup with `lugat-thuluth` while Sülüs draws its Ottoman
     * text, so the stylesheet can draw that small font larger.
     */
    _applyFontClass() {
        if (this._ottomanFont === THULUTH && this._fonts.ensure(THULUTH))
            this.actor.add_style_class_name('lugat-thuluth');
        else
            this.actor.remove_style_class_name('lugat-thuluth');
    }

    /**
     * The Çeviri answer as shown: in Rık'a, which writes kâf-ı nûnî only as
     * a plain kef, without the ڭ spellings (user rule).
     */
    _shownAnswer() {
        const answer = this._translateAnswer;
        if (!answer?.words || !answer.toOttoman || this._ottomanFont !== RUQAA)
            return answer;
        const words = answer.words.map(w => {
            const keep = w.options.flatMap((o, j) => o.includes(KAF_I_NUNI) ? [] : [j]);
            if (keep.length === w.options.length)
                return w;
            return {
                ...w,
                options: keep.map(j => w.options[j]),
                readings: keep.map(j => w.readings[j] ?? null),
            };
        });
        return {...answer, words};
    }

    _clearTimers() {
        for (const name of ['_translateTimer', '_promptTimer', '_toastTimer']) {
            if (this[name])
                GLib.source_remove(this[name]);
            this[name] = 0;
        }
    }

    _buildAppBar() {
        const bar = hbox('lugat-appbar');
        this._leftSlot = hbox('lugat-appbar-slot', {x_expand: false});
        this._backButton = iconButton('go-previous-symbolic', 'Geri', () => this._showPage('search'));
        this._leftSlot.add_child(this._backButton);
        this._title = new St.Label({
            style_class: 'lugat-title',
            x_expand: true,
            x_align: Clutter.ActorAlign.CENTER,
            y_align: Clutter.ActorAlign.CENTER,
        });
        this._rightSlot = hbox('lugat-appbar-slot', {x_expand: false});
        const translateIcon = Gio.icon_new_for_string(`${this._path}/icons/translate-symbolic.svg`);
        this._translateButton = iconButton(translateIcon, 'Çeviri',
            () => this._showPage('translate'));
        this._licensesButton = iconButton('help-about-symbolic', 'Lisanslar',
            () => this._showPage('licenses'));
        this._rightSlot.add_child(this._translateButton);
        this._rightSlot.add_child(this._licensesButton);
        bar.add_child(this._leftSlot);
        bar.add_child(this._title);
        bar.add_child(this._rightSlot);
        this.actor.add_child(bar);
    }

    _buildBody() {
        this._stack = new St.Widget({
            layout_manager: new Clutter.BinLayout(),
            x_expand: true,
            y_expand: true,
        });
        this._content = vbox('lugat-page');
        this._scroll = new St.ScrollView({
            hscrollbar_policy: St.PolicyType.NEVER,
            vscrollbar_policy: St.PolicyType.AUTOMATIC,
            overlay_scrollbars: true,
            x_expand: true,
            y_expand: true,
            child: this._content,
        });
        this._prompt = label('', 'lugat-prompt', {center: true});
        this._prompt.x_align = Clutter.ActorAlign.CENTER;
        this._prompt.y_align = Clutter.ActorAlign.CENTER;
        this._prompt.x_expand = false;
        this._sheet = vbox('lugat-sheet', {y_align: Clutter.ActorAlign.END, visible: false});
        this._toast = new St.Label({
            style_class: 'lugat-toast',
            x_align: Clutter.ActorAlign.CENTER,
            y_align: Clutter.ActorAlign.END,
            opacity: 0,
            visible: false,
        });
        this._stack.add_child(this._scroll);
        this._stack.add_child(this._prompt);
        this._stack.add_child(this._sheet);
        this._stack.add_child(this._toast);
        this.actor.add_child(this._stack);
    }

    _buildInput() {
        this._inputBar = hbox('lugat-searchbar');
        this._entry = new St.Entry({
            style_class: 'lugat-entry',
            can_focus: true,
            x_expand: true,
        });
        this._entry.clutter_text.connect('text-changed', () => this._onTextChanged());
        this._entry.clutter_text.connect('activate', () => this._submit());
        this._submitButton = iconButton('system-search-symbolic', 'Ara', () => this._submit());
        this._inputBar.add_child(this._entry);
        this._inputBar.add_child(this._submitButton);
        this.actor.add_child(this._inputBar);
    }

    _showPage(page) {
        if (this._page !== 'licenses')
            this._texts[this._page] = this._entry.get_text();
        this._page = page;
        this._hideSheet();
        this._backButton.opacity = page === 'search' ? 0 : 255;
        this._backButton.reactive = page !== 'search';
        this._translateButton.visible = page === 'search';
        this._licensesButton.visible = page === 'search';
        this._title.text = {search: 'LÜGÂT', translate: 'Çeviri', licenses: 'Lisanslar'}[page];
        this._inputBar.visible = page !== 'licenses';
        if (page === 'licenses') {
            this._renderLicenses();
            return;
        }
        this._entry.hint_text = page === 'search' ? 'Buradan aratın' : 'Cümle yazın';
        this._submitButton.accessible_name = page === 'search' ? 'Ara' : 'Çevir';
        this._submitButton.child.icon_name = page === 'search' ? 'system-search-symbolic' : 'go-next-symbolic';
        this._restoring = true;
        this._entry.clutter_text.set_max_length(MAX_LENGTH[page]);
        this._entry.set_text(this._texts[page]);
        this._restoring = false;
        if (page === 'search')
            this._renderSearch();
        else
            this._renderTranslate();
        this.focusInput();
    }

    _onTextChanged() {
        if (this._restoring)
            return;
        const text = this._entry.get_text();
        const query = text.trim();
        if (this._page === 'search') {
            if (query.length === 0) {
                this._searchAnswer = null;
                this._renderSearch();
            } else if (query.length >= LIVE_MIN_LENGTH) {
                this._search(query);
            } else if (!this._searchAnswer) {
                this._renderSearch();
            }
            return;
        }
        if (this._translateTimer)
            GLib.source_remove(this._translateTimer);
        this._translateTimer = 0;
        if (query.length === 0) {
            this._translateAnswer = null;
            this._renderTranslate();
            return;
        }
        this._translateTimer = GLib.timeout_add(GLib.PRIORITY_DEFAULT, TRANSLATE_DELAY_MS, () => {
            this._translateTimer = 0;
            this._translate(this._entry.get_text());
            return GLib.SOURCE_REMOVE;
        });
    }

    _submit() {
        const text = this._entry.get_text();
        if (text.trim().length === 0)
            return;
        if (this._page === 'search') {
            this._search(text.trim());
        } else {
            if (this._translateTimer)
                GLib.source_remove(this._translateTimer);
            this._translateTimer = 0;
            this._translate(text);
        }
    }

    _search(query) {
        this._helper.request('search', {q: query}, answer => {
            this._searchAnswer = answer;
            if (this._page === 'search')
                this._renderSearch();
        });
    }

    _translate(text) {
        this._helper.request('translate', {text}, answer => {
            this._translateAnswer = answer;
            this._chosen.clear();
            if (this._page === 'translate')
                this._renderTranslate();
        });
    }

    _setContent(children) {
        this._content.destroy_all_children();
        for (const child of children)
            this._content.add_child(child);
        this._scroll.vadjustment.value = 0;
    }

    _showPrompts(prompts) {
        this._scroll.visible = false;
        this._prompt.visible = true;
        if (this._prompts === prompts && this._promptTimer)
            return;
        this._stopPromptTimer();
        this._prompts = prompts;
        this._promptIndex = 0;
        this._prompt.text = prompts[0];
        if (this.actor.mapped)
            this._startPromptTimer();
    }

    /** Changes the prompt in turn; runs only while the popup is open. */
    _startPromptTimer() {
        if (this._promptTimer)
            return;
        this._promptTimer = GLib.timeout_add(GLib.PRIORITY_DEFAULT, PROMPT_INTERVAL_MS, () => {
            this._prompt.ease({
                opacity: 0,
                duration: PROMPT_FADE_MS,
                mode: Clutter.AnimationMode.EASE_OUT_QUAD,
                onComplete: () => {
                    this._promptIndex = (this._promptIndex + 1) % this._prompts.length;
                    this._prompt.text = this._prompts[this._promptIndex];
                    this._prompt.ease({
                        opacity: 255,
                        duration: PROMPT_FADE_MS,
                        mode: Clutter.AnimationMode.EASE_OUT_QUAD,
                    });
                },
            });
            return GLib.SOURCE_CONTINUE;
        });
    }

    _stopPromptTimer() {
        if (this._promptTimer)
            GLib.source_remove(this._promptTimer);
        this._promptTimer = 0;
        this._prompt.remove_all_transitions();
        this._prompt.opacity = 255;
    }

    _hidePrompts() {
        this._stopPromptTimer();
        this._prompt.visible = false;
        this._scroll.visible = true;
    }

    _toastMessage(message) {
        this._toast.text = message;
        this._toast.visible = true;
        this._toast.remove_all_transitions();
        this._toast.ease({opacity: 255, duration: 120, mode: Clutter.AnimationMode.EASE_OUT_QUAD});
        if (this._toastTimer)
            GLib.source_remove(this._toastTimer);
        this._toastTimer = GLib.timeout_add(GLib.PRIORITY_DEFAULT, TOAST_MS, () => {
            this._toastTimer = 0;
            this._toast.ease({
                opacity: 0,
                duration: 120,
                mode: Clutter.AnimationMode.EASE_OUT_QUAD,
                onComplete: () => {
                    this._toast.visible = false;
                },
            });
            return GLib.SOURCE_REMOVE;
        });
    }

    _copy(text, message) {
        St.Clipboard.get_default().set_text(St.ClipboardType.CLIPBOARD, text);
        this._toastMessage(message);
    }

    _renderSearch() {
        const fieldEmpty = this._entry.get_text().trim().length === 0;
        if (fieldEmpty) {
            this._showPrompts(SEARCH_PROMPTS);
            return;
        }
        this._hidePrompts();
        const answer = this._searchAnswer;
        if (!answer) {
            this._setContent([]);
            return;
        }
        if (answer.error === HELPER_MISSING) {
            this._setContent([this._missingCard()]);
            return;
        }
        if (answer.error) {
            this._setContent([label(answer.error, 'lugat-body')]);
            return;
        }
        const children = [];
        if (answer.header)
            children.push(this._header(answer.header));
        if (answer.rest.length > 0) {
            const rest = vbox('lugat-rest');
            for (const group of answer.rest) {
                rest.add_child(new St.Widget({style_class: 'lugat-divider', x_expand: true}));
                for (const entry of group)
                    rest.add_child(this._tile(entry));
            }
            children.push(rest);
        }
        this._setContent(children);
    }

    _header(h) {
        const box = vbox('lugat-header');
        const latin = label(h.latin, 'lugat-latin');
        if (h.ottoman !== null) {
            const ottoman = this._ottomanLabel(h.ottoman, 'lugat-ottoman');
            const button = new St.Button({
                style_class: 'lugat-ottoman-button',
                can_focus: true,
                accessible_name: 'Osmanlıca yazımı kopyala',
                child: ottoman,
                x_align: Clutter.ActorAlign.END,
            });
            button.connect('clicked', () => this._copy(h.ottoman, 'Osmanlıca yazım kopyalandı'));
            const long = h.latin.length + h.ottoman.length > 16;
            const row = long ? vbox('lugat-headword') : hbox('lugat-headword');
            if (!long) {
                latin.y_align = Clutter.ActorAlign.END;
                button.y_align = Clutter.ActorAlign.END;
            }
            row.add_child(latin);
            row.add_child(button);
            box.add_child(row);
        } else {
            box.add_child(latin);
        }
        box.add_child(label(h.meta, 'lugat-meta lugat-meta-line'));
        h.lines.forEach((line, i) => {
            const classes = line.isLabel ? 'lugat-meta' : 'lugat-sense';
            const gap = i === 0 ? 'lugat-gap-md' : line.isLabel ? 'lugat-gap-md' : 'lugat-gap-sm';
            box.add_child(label(line.text, `${classes} ${gap}`));
        });
        return box;
    }

    _tile(entry) {
        const box = vbox('lugat-tile-box');
        box.add_child(this._ottomanLabel(entry.arabic, 'lugat-tile-arabic'));
        for (const v of entry.vocalized)
            box.add_child(this._ottomanLabel(v, 'lugat-tile-vocalized'));
        box.add_child(label(entry.latin, 'lugat-tile-text'));
        box.add_child(label(entry.meta, 'lugat-tile-text'));
        for (const s of entry.senses)
            box.add_child(label(s, 'lugat-tile-text'));
        if (entry.pivotNote)
            box.add_child(label(entry.pivotNote, 'lugat-tile-text'));
        if (entry.sources.length > 0)
            box.add_child(this._sources(entry.sources));
        const tile = new St.Button({
            style_class: 'lugat-tile',
            can_focus: entry.term !== null,
            reactive: entry.term !== null,
            x_expand: true,
            child: box,
        });
        tile.connect('clicked', () => {
            this._entry.set_text(entry.term);
            this._search(entry.term);
            this._scroll.vadjustment.value = 0;
        });
        return tile;
    }

    _sources(sources) {
        const box = vbox('lugat-sources');
        const icon = new St.Icon({icon_name: 'pan-down-symbolic', style_class: 'lugat-icon'});
        const row = hbox('lugat-sources-row');
        row.add_child(label('Kaynaklar', 'lugat-tile-text'));
        row.add_child(icon);
        const toggle = new St.Button({style_class: 'lugat-sources-button', x_expand: true, child: row});
        const list = vbox('lugat-sources-list', {visible: false});
        for (const s of sources)
            list.add_child(label(s, 'lugat-tile-text'));
        toggle.connect('clicked', () => {
            list.visible = !list.visible;
            icon.icon_name = list.visible ? 'pan-up-symbolic' : 'pan-down-symbolic';
        });
        box.add_child(toggle);
        box.add_child(list);
        return box;
    }

    _wordText(i, w) {
        return w.options.length > 0 ? w.options[this._chosen.get(i) ?? 0] : w.source;
    }

    _resultText() {
        const answer = this._shownAnswer();
        return answer.words.map((w, i) => this._wordText(i, w)).join('');
    }

    _renderTranslate() {
        if (this._entry.get_text().trim().length === 0) {
            this._showPrompts(TRANSLATE_PROMPTS);
            return;
        }
        this._hidePrompts();
        const answer = this._shownAnswer();
        if (!answer) {
            this._setContent([]);
            return;
        }
        if (answer.error === HELPER_MISSING) {
            this._setContent([this._missingCard()]);
            return;
        }
        if (answer.error) {
            this._setContent([label(answer.error, 'lugat-body')]);
            return;
        }
        const colors = PALETTE[this._dark ? 'dark' : 'light'];
        const rtl = answer.toOttoman;
        const utf8 = new TextEncoder();
        const ranges = [];
        let markup = rtl ? RLM + TRANSLATE_LEAD : '';
        let position = utf8.encode(markup).length;
        answer.words.forEach((w, i) => {
            const text = this._wordText(i, w);
            const bytes = utf8.encode(text).length;
            let piece = escape(text);
            if (w.isWord && w.options.length === 0) {
                piece = `<span foreground="${colors.error}">${piece}</span>`;
            } else if (w.isWord && w.options.length > 1) {
                piece = `<span underline="single" underline_color="${colors.primary}">${piece}</span>`;
                ranges.push({start: position, end: position + bytes, index: i});
            }
            markup += piece;
            position += bytes;
        });
        const output = rtl
            ? this._ottomanLabel('', 'lugat-translate-ottoman')
            : label('', 'lugat-translate-latin');
        output.clutter_text.set_markup(markup);
        addPressHandlers(output, (x, y) => {
            const [ok, lx, ly] = output.clutter_text.transform_stage_point(x, y);
            if (!ok)
                return;
            const at = output.clutter_text.coords_to_position(lx, ly);
            const hit = ranges.find(r => at >= r.start && at <= r.end);
            if (hit)
                this._showOptions(hit.index, answer.words[hit.index], rtl);
        }, () => this._copy(this._resultText(), 'Çeviri kopyalandı'));
        const children = [output];
        const notes = [];
        if (answer.words.some(w => w.isWord && w.options.length > 1))
            notes.push('Altı çizili kelimelerin başka yazımları da var; seçmek için dokunun.');
        if (answer.words.some(w => w.isWord && w.options.length === 0))
            notes.push('Kırmızı kelimeler sözlükte bulunamadı; yazıldıkları gibi bırakıldı.');
        if (notes.length > 0) {
            const box = vbox('lugat-notes');
            for (const n of notes)
                box.add_child(label(n, 'lugat-meta'));
            children.push(box);
        }
        this._setContent(children);
    }

    _showOptions(index, word, rtl) {
        this._sheet.destroy_all_children();
        this._sheet.add_child(label('Yazımlar', 'lugat-sheet-title'));
        const chosen = this._chosen.get(index) ?? 0;
        word.options.forEach((option, j) => {
            const row = hbox('lugat-option-row');
            const texts = vbox();
            texts.add_child(rtl
                ? this._ottomanLabel(option, 'lugat-option-ottoman')
                : label(option, 'lugat-option-latin'));
            if (word.readings[j])
                texts.add_child(label(word.readings[j], 'lugat-meta'));
            row.add_child(texts);
            if (j === chosen)
                row.add_child(new St.Icon({icon_name: 'object-select-symbolic', style_class: 'lugat-check'}));
            const button = new St.Button({style_class: 'lugat-option', x_expand: true, can_focus: true, child: row});
            button.connect('clicked', () => {
                this._chosen.set(index, j);
                this._hideSheet();
                this._renderTranslate();
            });
            this._sheet.add_child(button);
        });
        this._sheet.visible = true;
    }

    _hideSheet() {
        this._sheet.visible = false;
        this._sheet.destroy_all_children();
    }

    _installText(state) {
        switch (state.phase) {
        case 'downloading':
            return state.progress === null
                ? 'İndiriliyor…'
                : `İndiriliyor… %${Math.round(state.progress * 100)}`;
        case 'installing':
            return 'Kuruluyor…';
        case 'failed':
            return 'Tekrar dene';
        default:
            return 'İndir ve kur (yaklaşık 11 MB)';
        }
    }

    _onInstallChanged(state) {
        if (state.phase === 'done') {
            this.refreshFonts();
            this._retryQueries();
            if (this.actor.mapped)
                this._toastMessage('Sözlük kuruldu');
            else
                this._pendingToast = 'Sözlük kuruldu';
            return;
        }
        if (state.phase === 'failed' && this._installLabel) {
            if (this._page === 'search')
                this._renderSearch();
            else if (this._page === 'translate')
                this._renderTranslate();
            return;
        }
        if (this._installLabel)
            this._showInstallState(state);
    }

    _showInstallState(state) {
        this._installLabel.text = this._installText(state);
        this._installButton.reactive = !this._installer.busy;
        if (this._installer.busy)
            this._installSpinner.play();
        else
            this._installSpinner.stop();
    }

    /** Sends the search and Çeviri queries again after the helper was installed. */
    _retryQueries() {
        const text = page => (this._page === page ? this._entry.get_text() : this._texts[page]) ?? '';
        const query = text('search').trim();
        if (query.length > 0)
            this._search(query);
        const sentence = text('translate');
        if (sentence.trim().length > 0)
            this._translate(sentence);
    }

    _missingCard() {
        const state = this._installer.state;
        const box = vbox('lugat-missing');
        box.add_child(label('Sözlük verisi kurulu değil', 'lugat-missing-title'));
        box.add_child(label(
            `Eklenti, sözlüğü ayrı kurulan bir yardımcı programla açar. Aşağıdaki düğme ${HELPER_ARCHIVE} dosyasını GitHub'daki indirme sayfasından indirip kurar. Eklenti internete yalnızca bu düğmeye bastığınızda bağlanır.`,
            'lugat-body'));
        if (state.phase === 'failed')
            box.add_child(label(`Kurulamadı: ${state.error}`, 'lugat-body lugat-install-error'));
        const content = new St.BoxLayout({style_class: 'lugat-install-content'});
        this._installSpinner = new Spinner(16, {hideOnStop: true});
        this._installSpinner.y_align = Clutter.ActorAlign.CENTER;
        content.add_child(this._installSpinner);
        this._installLabel = new St.Label({style_class: 'lugat-install-text', y_align: Clutter.ActorAlign.CENTER});
        content.add_child(this._installLabel);
        const installButton = new St.Button({
            style_class: 'lugat-install',
            can_focus: true,
            x_align: Clutter.ActorAlign.START,
            child: content,
        });
        this._installButton = installButton;
        installButton.connect('clicked', () => this._installer.start());
        installButton.connect('destroy', () => {
            if (this._installButton === installButton) {
                this._installButton = null;
                this._installLabel = null;
                this._installSpinner = null;
            }
        });
        box.add_child(installButton);
        this._showInstallState(state);
        box.add_child(label('Elle kurmak isterseniz dosyayı indirme sayfasından alıp içindeki README.txt\'yi izleyin.', 'lugat-meta'));
        const link = new St.Button({
            style_class: 'lugat-link',
            can_focus: true,
            x_align: Clutter.ActorAlign.START,
            child: new St.Label({text: 'İndirme sayfası'}),
        });
        link.connect('clicked', () => this._openUrl(RELEASES_URL));
        box.add_child(link);
        return box;
    }

    _renderLicenses() {
        this._hidePrompts();
        const box = vbox('lugat-licenses');
        box.add_child(label('LÜGÂT', 'lugat-app-name', {center: true}));
        box.add_child(label(`Sürüm ${this._version}`, 'lugat-body', {center: true}));
        const link = new St.Button({
            style_class: 'lugat-link',
            can_focus: true,
            x_align: Clutter.ActorAlign.CENTER,
            child: new St.Label({text: SITE_LABEL}),
        });
        link.connect('clicked', () => this._openUrl(SITE_URL));
        box.add_child(link);
        const row = hbox('lugat-switch-row');
        row.add_child(new St.Label({text: 'Dark mode', style_class: 'lugat-body', x_expand: true, y_align: Clutter.ActorAlign.CENTER}));
        this._darkSwitch = new PopupMenu.Switch(this._dark);
        this._darkSwitch.reactive = false;
        this._darkSwitch.connect('notify::state', sw => {
            if (sw.state === this._dark)
                return;
            this.setDark(sw.state);
            this._onDarkChanged(sw.state);
        });
        row.add_child(this._darkSwitch);
        const toggle = new St.Button({style_class: 'lugat-switch-button', x_expand: true, can_focus: true, child: row});
        toggle.connect('clicked', () => this._darkSwitch.toggle());
        box.add_child(toggle);
        box.add_child(this._fontSection());
        this._setContent([box]);
    }

    _fontSection() {
        const section = vbox('lugat-font-section');
        section.add_child(label('Osmanlıca font', 'lugat-section-title'));
        const sample = this._searchAnswer?.header?.ottoman || FONT_SAMPLE;
        const checks = new Map();
        let anyInstalled = false;
        for (const font of OTTOMAN_FONTS) {
            const installed = this._fonts.isInstalled(font.id);
            anyInstalled ||= installed;
            const texts = vbox();
            const name = `${font.script} · ${font.name}`;
            texts.add_child(label(installed ? name : `${name} · kurulu değil`, 'lugat-meta'));
            const sampleClass = font.id === THULUTH ? 'lugat-font-sample lugat-font-sample-thuluth' : 'lugat-font-sample';
            const preview = label(this._ottomanLead(font.id) + sample, sampleClass, {rtl: true});
            if (installed && this._fonts.ensure(font.id))
                preview.style = `font-family: ${this._fonts.cssFamily(font.id)};`;
            texts.add_child(preview);
            const check = new St.Icon({
                icon_name: 'object-select-symbolic',
                style_class: 'lugat-check',
                y_align: Clutter.ActorAlign.CENTER,
                visible: font.id === this._ottomanFont,
            });
            checks.set(font.id, check);
            const row = hbox('lugat-font-row-box');
            row.add_child(texts);
            row.add_child(check);
            const button = new St.Button({
                style_class: 'lugat-font-row',
                opacity: installed ? 255 : 128,
                x_expand: true,
                can_focus: installed,
                reactive: installed,
                accessible_name: name,
                child: row,
            });
            button.connect('clicked', () => {
                this._ottomanFont = font.id;
                this._chosen.clear();
                this._applyFontClass();
                this._onOttomanFontChanged(font.id);
                for (const [id, icon] of checks)
                    icon.visible = id === font.id;
            });
            section.add_child(button);
        }
        if (!anyInstalled)
            section.add_child(label('Fontlar sözlük verisiyle birlikte kurulur.', 'lugat-meta'));
        section.add_child(label('DejaVu Sans, Bitstream Vera lisansıyla; diğer fontlar SIL Open Font License 1.1 ile dağıtılır.', 'lugat-meta lugat-gap-sm'));
        return section;
    }
}
