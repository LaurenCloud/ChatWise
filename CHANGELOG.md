# ChatWise 1.1.1

## Battlegrounds

- Fixed a problem that could flood chat with the same battleground roster summary every frame. ChatWise now skips Forever's automatic summary. You may see individual join and leave notices, including departures after the match ends.

## Settings

- ChatWise now waits for Forever to finish loading its settings before adding controls. Channel filters and chat history still work during startup and after `/reload`.
- Fixed an issue with searching WoW settings. Both fade sliders still follow the **Fade chat messages** checkbox.

# ChatWise 1.1.0

## Keep recent chat through a reload

- After `/reload`, the General window restores recent messages in order, including messages from hidden channels. Check a channel again to reveal its retained messages. New arrivals get priority when the window reaches WoW's line limit.
- ChatWise saves this history locally per character on reload or logout. It can include whispers. A fresh login discards the saved history without displaying it. Unsent drafts still end on reload.

## Choose your tabs

- Open **Settings → AddOns → ChatWise → Tabs below chat** to choose which tabs appear for each character, including **Emotes**.
- You can now enable **LocalDefense**, **Trade**, **Trade (Services)** and **Trade (Local)**. They start hidden and appear only when the channel is available.
- Press **Tab** while typing to cycle through visible, available destinations. Hiding a tab leaves your current draft and incoming messages alone.

## Control message fading

- Under **Settings → AddOns → ChatWise**, turn off **Fade chat messages** to keep General messages visible until they scroll away.
- With fading enabled, set the delay from 1 to 300 seconds and the fade duration from 1 to 30 seconds. Changes take effect immediately for this character. The Combat Log and chat background stay unchanged.

# ChatWise 1.0.0

## Editing a draft

- **Click to edit.** Click between letters to move the blinking gold cursor. Drag to select text, or press **Left** and **Right** to move one character at a time.
- **Escape keeps your draft.** Press **Enter** to resume with the same destination, item links, and cursor position. If suggestions are open, the first Escape closes them. Drafts last until you send them, discard them, reload the UI, or log out.
- **× discards your draft** without sending it. Your next message starts empty with the same destination selected.
- **Tab switches destinations.** Cycle through Say, Party, Guild, Raid, General, and Reply without losing your place. Tab skips unavailable destinations and wraps to Say. This replaces Tab completion in the main chat box.

## Troubleshooting

Run `/chatwise click` to check the next click in your draft, or `/chatwise editor` to check text visibility as you type. Both reports stay local and leave out your message and recipient.

## Known issues

- The blinking cursor may stutter slightly when moving with the arrow keys.
- On some Party messages, the guildmate banner appears but the class icon beside the player’s name is missing.
