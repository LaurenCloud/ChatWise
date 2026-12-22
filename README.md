![ChatWise](artwork/ChatWise-banner.png)

[Download ChatWise for WoW Forever](https://github.com/LaurenCloud/ChatWise/releases/latest) · [Release notes](CHANGELOG.md)

## Features for WoW Forever

- **Character details for RP.** See a player’s race, level, and class icon beside their name when available.
- **Dungeon whispers.** Check a potential party member’s level and class right in their whisper.
- **Channel checkboxes.** Hide Guild during a dungeon or General when it gets toxic. Whispers still come through.

  ![ChatWise in Ironforge with General, OOC, and Guild checked, player levels, races, and class icons beside names, and Guild selected for the draft](artwork/ChatWise-chat-window.png)

- **Stay joined.** Hidden channels keep receiving messages. Check a channel again to see everything still in WoW’s chat history, in order. No `/leave` or rejoining.
- **Emote menu.** Browse by category or search by name, command, or alias. Click an emote to perform it on your target.

  ![ChatWise emote menu showing the search box, categories, and a page of slash commands](artwork/ChatWise-emote-menu.png)

- **Guildmate banner.** Spot guildmates outside Guild chat by the small banner next to their name.
- **Per-character settings.** Choose which sender details to show from the minimap button. Each character remembers its channel filters.
- **Tabs below chat.** Choose which tabs appear for each character in ChatWise settings. LocalDefense, Trade, Trade (Services), and Trade (Local) start hidden. Hiding a tab leaves incoming messages and the checkboxes above chat alone.
- **Chat history after a reload.** Use `/reload` and recent General messages return in order, including hidden channels. ChatWise saves this history locally per character on reload or logout. It can include whispers. A fresh login discards the saved history without displaying it.
- **Message fading.** In **Settings → AddOns → ChatWise**, choose how long messages stay visible in General and how quickly they fade. Turn off **Fade chat messages** to keep them visible until they scroll away.

## Editing a message

In the main chat box, the blinking gold cursor shows where your next character will go.

- **Click** between letters to place the cursor there. Drag to select text.
- **Left (←)** and **Right (→)** move the cursor without turning the camera. No Alt key required.
- **Tab** moves to the next available destination on the right, keeping your draft, item links, and cursor in place. You can also click a tab directly.

**Tab** replaces autocomplete. It cycles through visible destinations from left to right, skips **Reply** until someone whispers you, and wraps to the first available destination.

Press **Escape** to keep a draft and **Enter** to resume it. Click **×** to discard it without sending. Drafts do not survive a UI reload or logout.

## Manual installation

Download the ChatWise ZIP attached to the [latest release](https://github.com/LaurenCloud/ChatWise/releases/latest) and extract its `ChatWise` folder into `World of Warcraft/_forever_/Interface/AddOns/`. Restart WoW.

To carry settings over from SleekChat, close WoW and back up your WTF folder. In each character’s SavedVariables folder, rename SleekChat.lua to ChatWise.lua and change the SleekChat prefix on the saved variable names inside to ChatWise. Remove the old SleekChat addon folder before starting WoW. You can check sender lookup counts with /chatwise lookups.
