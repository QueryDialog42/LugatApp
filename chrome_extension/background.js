const WINDOW_KEY = 'lugatWindowId';

async function openWindow() {
  const window = await chrome.windows.create({
    url: chrome.runtime.getURL('index.html'),
    type: 'popup',
    width: 420,
    height: 760,
  });
  await chrome.storage.session.set({ [WINDOW_KEY]: window.id });
}

let showing = null;

async function focusOrOpen() {
  const stored = await chrome.storage.session.get(WINDOW_KEY);
  const id = stored[WINDOW_KEY];
  if (id !== undefined) {
    try {
      await chrome.windows.update(id, { focused: true });
      return;
    } catch (e) {
      await chrome.storage.session.remove(WINDOW_KEY);
    }
  }
  await openWindow();
}

/** Clicks during a running call share it, so a double click opens one window. */
function showWindow() {
  showing ??= focusOrOpen().finally(() => {
    showing = null;
  });
  return showing;
}

chrome.action.onClicked.addListener(() => {
  showWindow();
});

chrome.windows.onRemoved.addListener(async (id) => {
  const stored = await chrome.storage.session.get(WINDOW_KEY);
  if (stored[WINDOW_KEY] === id) await chrome.storage.session.remove(WINDOW_KEY);
});
