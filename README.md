![ChatWise](artwork/ChatWise-banner.png)

## Features for WoW Forever

- **Character details for RP.** See a player’s race, level, and class icon beside their name when available.
- **Dungeon whispers.** Check a potential party member’s level and class right in their whisper.
- **Channel checkboxes.** Hide Guild during a dungeon or General when it gets toxic. Whispers still come through.

  ![ChatWise in Ironforge with General, OOC, and Guild checked, player levels, races, and class icons beside names, and Guild selected for the draft](artwork/ChatWise-chat-window.png)

- **Stay joined.** Hidden channels keep receiving messages. Check a channel again to see everything still in WoW’s chat history, in order. No `/leave` or rejoining.
- **Emote menu.** Browse by category or search by name, command, or alias. Click an emote to perform it on your target.

  ![ChatWise emote menu showing the search box, categories, and a page of slash commands](artwork/ChatWise-emote-menu.png)

- **Draft destinations.** Switch between Say, Party, Guild, Raid, General, and Reply while keeping your text, item links, and cursor in place.
- **Per-character settings.** Choose which sender details to show from the minimap button. Each character remembers its channel filters.

## Manual installation

Download the [repository ZIP](https://github.com/LaurenCloud/ChatWise/archive/refs/heads/main.zip), open `ChatWise-main`, and copy the inner `ChatWise` folder into `World of Warcraft/_forever_/Interface/AddOns/`. Restart WoW.

To carry settings over from SleekChat, close WoW and back up your WTF folder. In each character’s SavedVariables folder, rename SleekChat.lua to ChatWise.lua and change the SleekChat prefix on the saved variable names inside to ChatWise. Remove the old SleekChat addon folder before starting WoW. You can check sender lookup counts with /chatwise lookups.
