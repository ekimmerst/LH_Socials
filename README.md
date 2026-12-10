<h1 style="color: #d9a94b;">LH Socials</h1>

<p>See which guild members and friends are online in a compact roster that opens from the edge of your screen.</p>

<p>LH Socials keeps your guild close without leaving another window open. A slim, colored handle stays docked at the screen edge; hover over it to see who's around, then move away to hide the roster again.</p>

<h2 style="color: #73c9c4;">What it shows</h2>

<ul>
  <li>Switch between the guild roster and your WoW and Battle.net friends with the tabs at the top, or press Tab while typing in the filter field. Each tab shows its online count, and the window keeps the same height when switching tabs.</li>
  <li>Online guild members and friends with available level, class-colored name and current zone.</li>
  <li>Filter the currently selected online roster by name as you type in the field above the list.</li>
  <li>Hover over a character for available rank, level, race, class, zone and note details.</li>
  <li>Click a member to start a whisper.</li>
  <li>Click Level, Name or Zone to sort; click the same heading again to reverse the order.</li>
  <li>Scroll through the roster when more than 20 members are online. Small arrows show when more names are available above or below.</li>
</ul>

<h2 style="color: #c78be6;">Position and color</h2>

<p>Open <strong>Options → AddOns → LH Tweaks → LH Socials</strong>. Unlock the narrow handle to drag it to the top, bottom, left or right screen edge, then lock it in place. The current color appears beside the color picker option. The page can reset the dock position, or you can use <code>/lh_socials reset</code>. Lock, position, color and sort order are saved per character.</p>

<h2 style="color: #73c9c4;">More LH addons</h2>

<p>Choose only the pieces you want. LH Socials and most companion addons require LH Tweaks.</p>

<ul>
  <li><strong>LH AuraBars:</strong> Compact bars for buffs, debuffs and spell cooldowns.</li>
  <li><strong>LH BuffReminders:</strong> Reminds you when selected class buffs are missing.</li>
  <li><strong>LH CooldownPulse:</strong> Flashes an ability icon when its cooldown finishes.</li>
  <li><strong>LH ExpBar:</strong> A minimal experience bar with rested XP.</li>
  <li><strong>LH HideMe:</strong> Hides selected parts of the default UI.</li>
  <li><strong>LH MailBags:</strong> Opens your bags at the mailbox, with optional closing.</li>
  <li><strong>LH Range:</strong> Shows melee range and configurable spell-range zones.</li>
  <li><strong>LH Stats:</strong> Shows money, free bag slots and remaining ammo below the minimap.</li>
  <li><strong>LH Tweaks:</strong> Provides the shared settings hub and UI tweaks.</li>
</ul>

<h2 style="color: #d9a94b;">Installation and feedback</h2>

<p><strong>LH Tweaks is required.</strong> Install both folders in <code>World of Warcraft/_forever_/Interface/AddOns</code> and restart the game. LH Socials reads the game's guild roster and WoW and Battle.net friends lists. Please report problems and suggestions if something behaves differently in your UI.</p>

<p>If the Friends tab stays empty while a friend is online, run <code>/lh_socials debug</code>. The copyable diagnostics show the WoW and Battle.net friend counts without exposing names.</p>

<h2 style="color: #73c9c4;">Changelog</h2>

<p><strong>0.5.3 - Forever</strong></p>

<ul>
  <li>Read the separate Battle.net roster so online Battle.net friends appear in the Friends tab; refresh it when their status changes.</li>
  <li>Open a Battle.net whisper when clicking a Battle.net friend.</li>
</ul>

<p><strong>0.5.2 - Forever</strong></p>

<ul>
  <li>Added a fallback for clients that expose WoW character friends through the legacy API.</li>
  <li>Added a copyable diagnostics window with <code>/lh_socials debug</code> to show friend-list API counts without revealing names.</li>
</ul>

<p><strong>0.5.1 - Forever</strong></p>

<ul>
  <li>Fixed online WoW friends missing from the Friends tab by using the game's online friend count and refreshing the roster when opened.</li>
</ul>

<p><strong>0.5.0 - Forever</strong></p>

<ul>
  <li>Added guild and friends tabs with online counts; filtering applies to the selected roster.</li>
</ul>

<p><strong>0.4.0 - Forever</strong></p>

<ul>
  <li>Added the guild roster member tooltip when hovering over a member.</li>
</ul>

<p><strong>0.3.0 - Forever</strong></p>

<ul>
  <li>Added a position lock and a live color swatch to the LH Socials settings page.</li>
  <li>Guild roster requests now run automatically on login and guild changes.</li>
</ul>

<p><strong>0.2.5 - Forever</strong></p>

<ul>
  <li>Online guild roster with whisper actions, sorting and scrolling.</li>
  <li>Auto-hiding screen-edge handle with per-character position and color.</li>
  <li>Scroll direction indicators placed inside the panel border.</li>
</ul>

<hr>
<p><sup>*</sup> Implemented with the help of Codex and GPT-6-SOL.</p>
