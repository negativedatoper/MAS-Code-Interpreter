--[[
    mas_code_interpreter.lua - Whole Workspace Parser
    Recursively searches the workspace for logic blocks.
    Displays opcode content and visual wire connectors.
    Read-only with respect to the source data.
    UPDATE LOG
    v8 (end of v8)
      - Background work changes: the moving wire markers now tick about 33
        times a second (0.03 s) instead of every frame, the Users tab polls the
        relay only while it is on screen, and the automatic join-code GUI scan
        runs less often and stops 15 minutes after join. These changes reduce
        background work.
      - The editor's completion popup now follows the caret when the file is
        scrolled: its vertical position subtracts the editor scroll offset and
        stays inside the pane, instead of drawing below the caret.
      - The physical I/O nodes, labels and wires now rebuild 0.005 s after a
        block changes, and the moving wire markers tick every 0.005 s. One
        bulk move updates all markers at once and 16 prebuilt colour shades
        replace per-tick colour objects, so the faster loop adds no lag. The
        Stats tab shows the last refresh time in seconds. A refresh reads each
        block's name, ClassId and version once and shares them, parts with no
        Inserted child are skipped after the first check, an unchanged wire
        signature skips its sort and join, and a steady refresh updates only
        the time row instead of the whole stats list. Wiring changes now
        rebuild only the port cubes and beams whose block changed: unchanged
        connectors, attachments, beams and markers are reused, and a moved
        block's existing ports move with it on the next wire sync.
      - Logic graph now converts to Luau: a Luau button in the graph header
        turns every block and signal id into one script and shows it in a
        window. View in editor opens it in the Editor tab as an unsaved
        buffer without writing a file, Save writes MAS_Code/LogicGraph.luau,
        and Copy copies the source. Every block becomes a handler on its
        ClassId ids and calls emit for its output signals; events, touches,
        prompts, delays, sequences, rate limits, randomizers, gates, GUI
        buttons and commands keep their payloads.
      - Logic graph -> Luau fixes: commands now store values with setVar and
        read them with getVar (logic gates too), so variables work across
        trees; compound commands no longer use += / -=; each event root gets
        its own function so two events that share a block do not run each
        other's branches; every walked block emits its output signal id;
        touch and prompt blocks bind all matching parts and retry for 15
        seconds while the workspace streams in; nil hits and missing
        Humanoids no longer error; rate limiters key on their signal; the
        command splitter keeps URLs, paths and "1/2" in one piece; quoted
        literals are checked strictly; nil graph parts are guarded; the Luau
        window has a Refresh button and View/Save/Copy rebuild the script.
      - Script loader fixes: compileAndRun reports loadstring errors without
        mixing up the result slots; game:HttpGet / HttpGetAsync is read and
        called through a pcall helper that tries both the colon and plain
        call forms (update check, loader download, Scripts tab checks); the
        Hydroxide preset wraps its HttpGetAsync load in pcall; presence
        publish wraps JSONEncode in pcall; the join button fires only one of
        Activated / MouseButton1Click instead of both.
      - Generated graph scripts can now be stopped. The chunk returns a stop
        function and registers getgenv().MAS_StopClientReading(). Calling either
        disconnects every event and listener the generated script created and
        stops emit from firing.
      - The Users tab now refreshes itself every 20 seconds, always on with
        no switch. Refresh still polls the relay at once.
      - New data collector globals for Editor scripts, plain globals with no
        setup step: getRank(name), getRankJson(name), isRanked(name),
        isAdmin(name), isMAS(), getVersion(), getJoinCode(), getPlaceInfo(),
        getPlaceInfoJson(), getPlayers(), getPlayersJson(), getPresence() and
        getPresenceJson(). They only read data and are removed on unload.
      - New Info tab in the Editor tab strip. It lists the MAS script APIs:
        the MAS_... globals, LocalRequire, ExecuteCommand and the masInterpreter
        helpers. Click a file tab to return to the code. All of them are plain
        globals in Editor Run and Exec chunks with no setup step or flag:
        MAS_StopClientReading is always installed, and MASCodeEditor is always
        available without MAS_CODE_DEBUG.
      - ExecuteCommand(command) is a new editor API, installed like
        LocalRequire into the executor globals and removed on unload. Any
        script run from the Editor tab (Run or Exec) can call it to send a
        command through HD Admin's RequestCommand; a missing ; prefix is
        added. It returns true and the sent command, or false and the reason.
        The README Editor tab section documents it.
      - Commands are not sent when you have no rank on the server. The
        Command box, ExecuteCommand and the generated graph script read your
        own rank from RetrieveServerRanks first; an unranked player gets a
        clear refused message instead of a quiet server refusal. A ranked
        player's command still goes through HD Admin's RequestCommand, which
        checks the command's own required rank on the server.
      - New Crashing tab with one button and a Parts per second box plus a
        Target part amount slider. The button is enabled only when the local
        player holds btools (Building Tools) or has an HD Admin rank of
        Admin or higher, read from RetrieveServerRanks and RetrieveRanksInfo.
        Pressing it selects all parts and then duplicates them (each new
        part is a copy of an existing part), repeating until the target
        part amount (the slider, default 100000) is reached. New parts are
        parented to the folder the source parts are in, then says Done.
        Only parts are duplicated; the logic blocks' physical I/O nodes
        and wires are left alone.
        The rate box paces the duplicates.
      - Fixed the logic graph opening on empty space: a fresh open (and a
        reopen with Remember graph layout on) now zooms and pans the canvas so
        every node, main root branches included, sits centred in the viewport.
        Refresh still keeps the camera you were looking at.
      - Fixed the logic graph header buttons overlapping: Vacant IDs, → Luau,
        → JSON, Import JSON, Edit mode and All types now sit left to right in a
        horizontal scroll strip on a second toolbar row, with the search box
        pinned on the right, so no button draws over another at any width.
      - Logic graph editing mode: an Edit mode button appears in the graph
        header and is only available when you hold btools (Building Tools) or
        your HD Admin rank is Admin or higher, checked live with the same rank
        and btools read as the Crashing tab. In edit mode every node shows an
        edit button (command text for CommandExecutor blocks, input signal ids
        for wiring, and the full block payload as JSON) and a W button that
        wires one node's first output signal into another node. Clear inputs
        disconnects every wire on a block. Edits are written to the block's
        client-side Inserted payload and ClassId attribute, then the graph
        refreshes in place.
      - Zoom controls for the logic graph: the graph toolbar now has Zoom Out,
        Zoom In and Fit buttons. They share the mouse wheel zoom code, so the
        wheel, the buttons and Fit all keep the world point under the cursor
        (or the viewport centre) fixed while the scale changes.
      - The edit panel has a Reset button that reloads the command text,
        input ids and data JSON from the block's current values, so you can
        undo in-memory edits without saving.
      - JoinEvent and LeaveEvent now report their target value as an output
        signal, so the world wiring creates the output node and beams and
        the logic graph shows the same connection.
      - New event hooks for Editor scripts, plain globals like the data
        collectors: onJoin(fn), onLeave(fn), onSpawn(fn), onDeath(fn),
        onChat(fn), onTouch(classId, fn) and onPrompt(classId, fn), each with a
        ...Json twin (onJoinJson, onChatJson and so on). The callback gets one
        table. Every table has event (a string: join, leave, spawn, death, chat,
        touch or prompt), plr (player name), displayName and userId (number).
        Chat adds msg (chat text). Spawn adds character (the character model
        Instance). Touch adds blockId, part (name of the touched part) and hit
        (the touched part Instance). Prompt adds blockId, prompt (prompt name)
        and promptInstance (the ProximityPrompt Instance). The Json twin gets a
        JSON string instead of a table, with the same string and number fields;
        Instance fields stay out, for example
        {"event":"chat","plr":"p0rtant","displayName":"p0rtant","userId":7582175129,"msg":"hello"}.
        Each call returns a stop function; unload disconnects every listener.
      - New Players tab: lists every player in the server with their HD Admin
        rank (rank name and number when the server runs HD Admin), account age,
        live distance from you and health. Search filters by name, @username or
        user id. Teleport moves your character next to that player, and Copy
        info copies their display name, @username and user id. The list updates
        by itself while the tab is open, and ranks are re-read every 15 seconds.
      - New Settings -> Auto-reload after teleport toggle: queues this script
        with queue_on_teleport to re-read the script file from the executor
        workspace and run it on the next server, so the window comes back after
        a hop without a manual re-execute. The status line says when the queue
        call or the script file is missing.
      - Fixed errors found in the final v8 check: Model tab Export logic graph
        called a nil NS.exportGraphJson and read graphNodes outside its scope,
        and Import logic graph called a local that only existed inside the
        graph window; saved loader URLs were not loaded back from settings;
        the Merge models toggle was read before its local existed so it never
        applied; the console Copy button read consoleLines before its local
        declaration; graph JSON import read content and scale before they
        existed; the build focus hold handler used a PlayersService name that
        was not in scope; the Stats focus button called an undefined
        getBuildInfo; and the Auto Prompt preset carried a broken copy of the
        build info overlay (undefined Theme, hud, settings, getBuildInfo)
        that stopped the preset before its window was built.
      - Fixed the Crashing tab rejecting normal btools: the check now ignores
        spaces and case ("Building Tools", "BuildingTools", "Building Tools by
        F3X", "B-Tools" all match), accepts classic HopperBin tools and looks
        one level deeper inside the character and backpack for wrapped tools.
      - Logic graph JSON snapshot fix: the export stores each part as its full
        name string instead of an Instance, so the snapshot encodes and saves;
        the → JSON window now writes MAS_Models/LogicGraph.json and shows the
        real save result. Import finds the workspace part by that name, writes
        the block data into its Inserted payload and its input signal ids into
        the ClassId attribute. It no longer puts Lua tables into SetAttribute
        (Roblox rejects them). The masInterpreter.importGraphJson hook now
        calls defined helpers instead of nil locals.
      - Auto-reload now also finds this script when the executor saved it under
        another name, by checking the header of .lua files in the workspace
        root and MAS_Code.
      - Editor syntax colours now cover long files too: the 60,000-character
        cutoff is gone, so files up to the 195,000-character editor cap keep
        their colours, painted in stacked line chunks (same as before for long
        files). Long lines are cut at a whole escaped entity, not inside one.
      - Editor mouse selection now works past roughly the first 400 lines: a
        TextBox only hit-tests its first 16,384 glyphs, so clicks and drags
        lower down snapped back near the top. The pointer is mapped to a byte
        offset by hand (click, drag, shift-click, double-click word select and
        drag auto-scroll), and the selection is kept after mouse release.
      - Editor performance on long files: highlighting and chunk splitting are
        single-pass and about twice as fast, caret/selection/status read a
        cached line index instead of rescanning the text, cursor moves no
        longer rebuild the completion list when the word did not change, the
        mouse mapper costs one multiply per column, and layout work is skipped
        when the height and line count did not change.
      - Editor highlighting and chunk splitting micro-optimised: number and
        identifier runs are scanned with pattern matches instead of byte
        loops, escaping skips the work when a token has no & < or >, chunk
        newline counting no longer runs gsub per piece, the hot string
        library calls are localized in the highlight and split loops, and
        syntaxHighlight caches each line's tokens so a one-line edit only
        re-processes the changed lines (splitCodeChunks caches whole
        RichText results).
      - Mouse-down on the editor now adds the GUI inset to InputObject.Position
        (mouse down uses the AbsolutePosition space, drag uses
        GetMouseLocation), which fixes the small vertical selection offset.
      - New Find and Replace in the Editor tab: the sidebar Find button, or
        Ctrl+F while the code pane is focused, opens a find bar over the code.
        It searches the active file case-insensitively, selects each match and
        scrolls it into view, and steps with Prev / Next (Enter in the find
        box jumps to the next match). Replace replaces the current match or
        the next one; Replace All replaces every match at once. Escape closes
        the bar.
      - Editor readability: code text is 15 px instead of 14 px, the gutter
        line numbers and comment colour are brighter, and a faint band marks
        the current line while the code pane has focus. The caret, selection
        bands and mouse mapping use the same measured metrics as the glyphs.
      - End of v8. This is the final v8 build.
    v7
      - New Server tab: read-only inspection of the HD Admin server this game is
        running. Refresh server info prints the server name, category,
        access and description from SSGeneral. Read rank ladder pulls Ranks,
        PermRanks and Permissions from RetrieveRanksInfo instead of trusting
        a wiki table, and it is the only authority: the live ladder is 0
        Player, 1 VIP, 3 Mod, 5 Admin, 7 Head Admin, 10 Server Owner, 11
        Overseers, 12 Developer, so the numbers some pages publish are
        wrong. Who is ranked here lists RetrieveServerRanks entries and says
        plainly whether you personally are ranked, because the entries
        belong to whoever the server ranks and that is not always you.
      - The Server tab has a Command box. Type a command and press Enter, or press
        Send command. It sends through HD Admin's RequestCommand; a command
        without the needed rank returns quietly and does nothing, so the
        label says it was sent and does not claim success. Text without a
        prefix gets ";" added automatically. That refusal was measured on a
        live server: ;speed me 100 left WalkSpeed at 16 and ;god me left
        MaxHealth at 100 while the server pushed an Error event back.
      - Every remote shape in the Server tab was verified against a running server
        before being written: SSGeneral, SSLighting, SSTools, SSGlobalSaves,
        SSMapSaves, RetrieveRanksInfo and RetrieveServerRanks all answer
        without rank, while SSStats and SSTeams are gated and return nil.
        HDAdminMain is unreachable from an injected script because
        _G.HDAdminMain is nil and getgenv is a different table, so
        everything goes through Signals:FindFirstChild instead.
      - New Server icon is drawn, not a glyph: three stacked rack slots with a
        status dot, so it cannot fall back to a missing character the way a
        BuilderIcons name might.
      - Users tab rebuilt as big stat cards: display name, @username, user id,
        script version, last-seen age, and tiles for Place ID, Join code, Place
        and Server ID. Join teleports to another server with
        TeleportToPlaceInstance; if the place is restricted or the teleport
        fails, the button says so and Copy info copies the place link, join
        link, server id and join code instead. Inside Make a Server! the Join
        button uses the target's server code: it fills the game's own code box
        and presses the game's Join button, so the game runs its own teleport
        and the same button also reaches restricted servers. If that lobby box
        is not found, the code is copied to the clipboard for pasting. The tab
        also has a live search box, a Refresh button and a Clear button.
      - Presence leaves at once: a copy sends a leave message when the script
        unloads or the local player leaves, and same-server rows are checked
        against Players, so a player who left drops off on the next 30 second
        poll instead of waiting for the four minute heartbeat window.
    v6
      - Sub-tabs exist: Tab:CreateSubTabs({...}) puts a tab strip inside any page
        and re-points the row factory at the visible one, so widgets built
        after the call land on the right page. The Update Log uses it: v6
        notes, the full changelog and the update check are now three pages
        instead of one long scroll.
      - Note: Stats, Model, Validate and Settings are Make a Server! features;
        Export, Scripts and Editor work everywhere.
      - Theme switching rebuilt: hand-built panels repaint themselves through a
        shared style-repaint list, missing palette slots fall back to the
        defaults capture, and Ocean, Orange and Violet gained the AccentText
        they were missing. The saved style now re-applies after the window
        builds instead of carving a broken one into it.
      - Custom UI style: Settings -> UI style has a Custom (RGB) entry with three
        red, green and blue sliders and a live swatch. The accent you pick
        becomes the whole palette - the greys are generated from its hue at
        low saturation, so a crimson accent gives warm charcoal instead of
        the same flat grey - and the choice is saved with the settings.
      - Style switching actually repaints now: every element remembers which
        palette slot it was painted from, so picking a style rewrites the
        window, the strokes, the drawn tab icons and the Rich Text panel
        instead of only the accent.
      - Fixed the theme switch crash on EditorTheme.repaint: the editor palette
        table is declared far below the style applier, so the applier was
        reading a nil global. It now uses a forward declaration and skips
        the repaint when the editor has not been built yet.
      - Rich Text buttons now wrap what you highlighted: select a word, press <b>,
        and it becomes <b>word</b>. The editor remembers the selection
        because clicking a button blurs the TextBox, which otherwise reports
        an empty caret and wrapped the wrong text.
      - The <br> quick button now inserts one line break where you are: it
        replaces a selection instead of wrapping a pair around nothing, and
        leaves the caret after the break so you can keep typing.
      - Fixed "attempt to index nil with 'Instance'" when switching UI style: the
        style applier was written before the window existed, so it read an
        undeclared global. It now uses a forward-declared main window
        handle, and the window close handler no longer binds to the Auto
        Prompt window.
      - Rich Text quick buttons no longer duplicate the buffer: they read the
        caret position and selection as 1-based caret marks, so the tags
        wrap the selection (or drop an empty pair at the caret) instead of
        copying the whole text.
      - Rich Text tab layout rebuilt: the preset bar, format buttons, colour
        swatches and font row each get their own line above the editor
        instead of stacking on top of the source and preview boxes.
      - Fixed a crash when the build-focus helper started: it reached for a
        RunService global that was never declared, so the heartbeat that
        steps the camera tween now fetches the service directly (same for
        the constellation Heartbeat).
      - The Rich Text panel and its HUD constants now build inside their own
        function instead of directly in the main chunk, so their locals no
        longer share the 200-register budget with the rest of the script.
      - Fixed the register overflow: the Rich Text palette constants and the HUD
        colours now live in tables, so the main chunk no longer runs out of
        local registers when the compiler allocates the editor's colours.
      - New Rich Text tab: type or paste Roblox RichText markup in the left box
        and it renders live beside it, with the fonts, colours, stroke and
        line breaks a real TextLabel shows. Formatting buttons (bold,
        italic, underline, strike, break, stroke, font, small caps), colour
        swatches and font chips wrap the selection or drop an empty pair at
        the caret, so nothing has to be retyped. A tag walker names
        unbalanced or unknown tags in the header instead of letting the
        preview quietly disagree with the result, and Copy, Paste, Clear and
        Save (to a .txt in MAS_Code) sit next to five templates.
      - Build info overlay: the two parts the game resizes when your build hits
        its part limit (build.Info.firstPart while shrinking, lastPart while
        growing) are now labelled on screen with corner brackets that tint
        with distance, so you can see which part is holding the count up. It
        runs off one 20 Hz heartbeat and does nothing while it is off.
        Settings -> Build info overlay turns it on or off and sets the near
        distance; the Stats tab has a button that focuses the part that
        limited the build (the camera sweeps onto it and hands control
        straight back).
      - Model tab: Show model folder prints the folder the import list scans, the
        executor workspace, whether isfolder accepts it and the first
        entries listfiles returns - which is what tells you why the picker
        says No model files found.
      - Scripts tab remembers loader URLs: Save current URL keeps up to 20
        https:// loaders newest first in the settings file, the Saved URLs
        dropdown refills the URL box, Remove current URL deletes one, and
        Load saved URL runs it. Entries survive a re-execute and anything in
        the file that is not an https:// string is ignored.
      - UI styles: Settings -> UI style repaints the whole window - nine palettes
        (Default, Ocean, Orange, Red, Peach, Mint, Violet, Gold, Mono) that
        change the accent and the greys around it across every tab, toggle,
        text box, drawn tab icon, build marker and the editor surface, with
        hover shades derived from the accent so a red window never flashes
        blue. The choice is saved with the settings and applied before the
        first frame after a re-execute.
      - Tab icons: Validate, Settings, Editor and Users now have icons of their
        own (check, sliders, pen and person), so every row in the sidebar
        has one; they tint with the selected tab like the drawn Stats, Model
        and Update Log icons.
      - Model import is much faster: names are grouped (one SetName call per
        distinct name instead of one per part), the four property syncs
        travel as chunks with all four calls in flight at once, and meshes,
        textures, decorations, ClassId configuration and the group are sent
        as list chunks instead of one round trip each. A plain build needs
        about half the server calls it did before and textured or
        logic-heavy builds save far more; the visual refresh now happens
        once at the end instead of several times mid-import.
      - New Scripts preset: Auto Prompt (VLib) - an autofarm window that fires
        ProximityPrompts near your character, with auto-fire, instant hold,
        a once-only hold button and delay/range sliders. It is the CalmLib
        original ported to VLib, runs inline with no loader URL, and
        toggling off stops its loop at once.
      - New live console under the editor: print, warn and errors from anything
        Exec or Run starts appear as they happen, coloured by kind, with
        Copy and Clear in its header and the tail followed automatically
        unless you scroll up to read history. It also fills the empty band
        that used to sit under the editor: the panel had a fixed 520 px
        height, so the rows below the editor were never painted by anything,
        and it now sizes itself to its contents.
      - Saving and loading keeps every mesh: a SpecialMesh child in a .rbxm
        (such as an R6 Head or Torso mesh) lost its MeshType and came back as
        an empty FileMesh, so the head did not show, a scaled SpecialMesh on a
        MeshPart came back unscaled, and a mesh with no id could fall back to
        Regular, which is not an Enum.MeshType item. Every entry now records
        its MeshType, so Head, Torso, Wedge, Sphere, Cylinder and Brick meshes
        return as themselves in the JSON, .rbxm and chunked import paths. An
        older JSON file with no MeshType and an empty MeshId gets Head or
        Torso from the part name and Brick otherwise, instead of an invisible
        FileMesh, and capitalised keys such as MeshId or MeshType are read too.
      - Logic graph additions: a Vacant IDs button opens a sub-window that lists
        every unused whole-number ClassId from 1 to 9999 as intervals (for
        example 1-9100, 9102-9999); decimals and ids outside 1-9999 are
        ignored. Every node now has an F button in its top-right corner next
        to i and TP; clicking it opens a separate Fire node window for that
        node. The window fires the node's own ClassId (the first whole id
        from 1 to 9999 on the block); nodes with no ClassId fall back to the
        lowest vacant temp id. Its firing player dropdown lists the players
        in the server, and the field still accepts a typed name. Press Fire
        ;signalas to send the HD Admin command ;signalas <player> <id>
        through RequestCommand; the window reports Sent or the error it got
        back, and closing it releases the temp id. It reports Sent or the
        error it got back, and closing the node releases the temp id again.
      - Helpers are now methods on one namespace table (the NS table) instead of
        one chunk local each: the main chunk declares 109 locals where it
        used to declare 207, well under Roblox's 200-local register cap that
        stopped the script before its window could be built.
    v5
      - The window is resizable from any edge or corner (480x300 minimum,
        clamped to the viewport); minimize restores the dragged size and the
        editor relayouts live while resizing.
      - Window and tab pages are plain Frames again instead of CanvasGroups, so
        text (notably editor code) renders at native resolution; the editor uses
        14px code with a 14px line height, which is what Font.Code lays out.
      - The code pane has one glyph renderer: the text box keeps input, focus and
        the real text but hides its own letters, and a single RichText layer paints
        the colouring. Selection bands and the blinking caret are drawn by hand from
        CursorPosition/SelectionStart so nothing double-draws when you select all.
      - Exec runs the selection, or the whole buffer when nothing is selected, and
        reports the value a single-line expression returns; Run still runs it all.
        The caret/selection is remembered across the focus loss that a toolbar
        click causes, so Exec still sees the text you picked.
      - New Users tab: a live list of copies of this script running right now,
        fed by a small heartbeat through the public ntfy.sh relay. Only display
        name, user id, place, server id and join code are sent, Settings -> Live presence
        turns it off, and the relay is rate limited to 250 heartbeats a day.
      - The title-bar cross runs the same teardown as Destroy GUI, so closing the
        window never leaves billboards, wires, graph copies or connections behind.
        Window.OnClose takes one handler function, so a window can pass its own
        close callback to the library.
      - The - button shrinks the window to a small logo with the window title at
        the top edge of the screen. Drag the logo to move the strip, or click it
        to expand back to the old size and place.
      - Fixed the editor code cutting off on long files: Roblox draws at most
        16,384 glyphs in one TextLabel, so the coloured text now paints as a
        stack of labels that each stay under that limit. Selected text stays
        visible.
      - Editor path handling resolves . and .. segments and normalizes joined
        paths; recursive delete refuses to leave the folder it started from and
        delfile/delfolder results are verified before reporting success.
    v4
      - New Editor tab: multi-file Luau editor with tabs, a MAS_Code file
        browser, folder navigation, new file/folder, rename, delete, save and
        save-as, line numbers, dirty markers, Luau syntax check and Run; files
        use the executor file API and keep arbitrary paths you type.
      - The window can be resized by dragging any edge or corner (480x300
        minimum, clamped to the viewport); minimize restores the dragged size
        and the editor relayouts live.
      - Removed the window and tab CanvasGroups so editor text renders at native
        resolution instead of through a blurred group canvas; editor text is 14px.
      - Update Log checks the published version at
        https://pastebin.com/raw/Kj7ktJZE, compares it with v6, reports up to
        date/update available and marks the window title when a newer release
        exists. The check also runs once in the background at startup.
      - New Scripts tab: preset external loaders (Infinite Yield, Dark Dex,
        Dex++, Cobalt Spy, Hydroxide, SimpleSpy) plus any direct HTTPS URL;
        Infinite Yield, Dark Dex and Dex++ use loadstring(game:HttpGet(...)),
        the tab checks loadstring/HttpGet support, warns before running
        third-party code, and can copy the loader code.
      - Model tab scans MAS_Models and up to three levels of subfolders, filters
        by name/folder, and adds a single-select "Pick import file" dropdown.
        RBXM imports no longer get .json appended; rename/duplicate keep their
        subfolder, and Copy selected path is new.
      - Import refuses to run without server-sided Building Tools and equips one
        copy when it sits in the backpack; the local-parts fallback is gone.
      - Model tab exports and imports binary .rbxm as well as JSON. Exported
        models and autosaves never contain script source (Inserted payloads, including
        LocalScript source); import still reads old backups that include them. RBXM
        export writes uncompressed chunks Studio accepts; RBXM import reads
        uncompressed and LZ4 chunks, rejects Zstd with a short message, and rebuilds
        the same parts, lights, decals and mesh ids.
      - Model tab: Saved models dropdown, model info, rename, duplicate,
        two-click delete, clipboard copy/paste, download from URL, multi-select
        import queue, merge mode and five-minute autosave snapshots.
      - Backup name works outside MaS too, so export-only places name their file.
      - Import creates anchored parts first, applies their behavior, then creates
        loose parts; twelve parts stay in flight, with names and finalisation in parallel.
      - New Validate tab: unconnected inputs, duplicated output signals, and
        Focus next issue: the camera flies to the block and holds until you move
        (15s cap) while a highlight, outline and caption mark it for a minute.
      - Stats list a per-opcode breakdown; the Main tab gained Freeze visuals.
      - Input/output ports cluster in two tight rows in the centre of each block
        and wires attach to the ports, so ports no longer stack on one point.
      - Refresh pass caches ClassId/signal extraction and parsed labels, indexes
        ports once per rebuild instead of rescanning each block for every wire,
        and reuses the startup part scan. Stats breakdown labels opcodes by name
        instead of showing blank class fields.
      - Refresh selection keeps only the nearest render-limit blocks instead of
        sorting every candidate, payload signatures use a version counter instead
        of copying the JSON, connectors/validation reuse the decoded data map, and
        the Inserted child lookup is cached and revalidated across the data, label
        and wire paths, nearest-block selection no longer makes a table per
        candidate, label cleanup uses a refresh generation instead of a set, and
        wire building reuses the input-target map, hoists port lookups, compacts
        dead links in one linear pass, clears only the parts it actually wired
        instead of rescanning the workspace, and reuses its data/render/signature
        buffers between refreshes. Visual/wire signatures now compare fields
        instead of allocating key strings, distance checks skip a per-part vector,
        command blocks cache their parsed signal ids, generated GUI instances skip
        the generated-visual walk, and two unused port debug attributes are gone.
      - New Settings tab persists label scale/background transparency, ClassId
        visibility, label style, wire animation/thickness and Low/Balanced/High
        render presets in MAS_Code_Interpreter_settings.json; changes save
        automatically and load at startup. Wire dots can be disabled to leave
        static beams.
      - Logic labels have four styles: Detailed, Compact, Badge and Minimal.
      - Logic graph settings can hide connection wires, pause the drifting
        backdrop, fade the window background, and remember its size, pan and zoom
        across sessions; Reset graph layout returns it to the centred default.
      - Settings booleans now preserve false. Before this, any toggle turned off
        fell back to its default on the next execution instead of staying off.
      - VLib is embedded instead of fetched from GitHub at startup. Only the
        window/tab, label, button, toggle, textbox and dropdown controls are kept;
        icon fonts are cached, drag connections are released, button actions no
        longer wait for the press flash, default toggles no longer run their
        callbacks while the window is still being constructed, and long textbox
        labels wrap instead of sliding under the input.
      - Repeated signal ids no longer stack duplicate beams or make validation
        count one block as two emitters; Main has a Rescan workspace now button.
      - Fixed the billboard mass-rebuild throttle, which could postpone recovery
        forever after every label was deleted at once; import name failures can no
        longer leave the import's finish loop waiting forever, an unexpected
        import error clears the visual refresh suppression, refused imports report
        their actual reason instead of "nil", an already-equipped build tool gets
        a short SyncAPI replication wait, and Delete selected only confirms twice
        on the same file.
    v3.1
      - The Logic Graph lists every block kind, including JoinEvent, LeaveEvent
        and GUIBrick; a brick appears only when one of its buttons sends a
        signal, and then lists that button and its signal ids.
      - The type filter is a checkbox menu, so several kinds can be ticked at
        once and the title counts what is shown.
      - Blocks that emit a signal get a small ▼ button in the corner with their
        payload, signals and connection count; the payload text stays centred.
      - Graph search reads the plain payload, so ";r" finds ";r6 plr", and a
        lone "/" in a command block starts a new line instead of running on.
      - Search understands "signal:9201,9203 luck" (signals plus text) and the
        syntax now lives behind a [?] button instead of a long placeholder.
      - Every node has an (i) button in its top-right corner that opens a small
        black card with its input and output signal ids, and a TP button that
        drops the character next to that block in the world.
      - Destroy GUI button in Main: unloads the whole interpreter without
        re-executing, including the neon signal balls, connector cubes, labels,
        wires, graph and window.
    v3
      - Only Make a Server! shows the full window; any other game gets a single
        Export tab with no scanning, billboards or graph work at all.
      - Import is MaS-only (there is no build remote elsewhere).
    v2
      - Model tab: export the workspace build to a local JSON file and import
        it back through the game's build remotes (offset, progress, grouping).
      - Export skips Terrain, player characters and the interpreter's own wires.
      - Labels and wires refresh in place instead of rebuilding every billboard,
        so moving a part no longer freezes the client.
      - Logic gate operators fixed: 0 ==, 1 <=, 2 >=, 3 <, 4 >.
      - Logic gate nodes in the Logic Graph now read as a black box: the
        comparison on the first line, then indented true-> and false-> branches.
      - Block payloads and ClassId values are decoded once and cached, and
        unchanged blocks skip the label parser; startup scans once less and a
        running import refreshes the visuals once, at the end.
      - Added the Update Log tab.
    v1
      - Workspace scan, logic block billboards, wire connectors, stats.
      - Logic Graph with per-kind code boxes.
--]]
-- @version 5
--[[
	to add:
	Graph path tracing — select two nodes and highlight the signal path between them; optionally show the blocks connected to a selected node
	Add import progress details by stage, with clearer reporting for failed remotes and skipped parts.
	Let users select a block in the graph and highlight its matching world part, or vice versa.
	report outputs with no receivers, invalid or empty signal IDs, malformed payloads, and possible logic blocks that can never be reached.
	^also add option to disable certain checks
Main and visuals
Search workspace blocks by name, opcode, signal ID, or payload; jump the camera to a match.
Click-to-inspect labels to copy a block’s payload, ClassId, or signal IDs.
Visibility presets such as “labels only,” “wires only,” and “everything off.”
Quick controls for render limits with preset buttons and a live count of blocks currently in range.
Refresh status indicator showing when a scan is running, queued, or complete.
Temporary hide/show hotkey for labels and wires, separate from hiding the whole window.
Undo last visual change for accidental setting changes or a mistaken rescan.
Logic Graph
Fit graph to window and center on selected node buttons.
Remember the last search and type filters when the graph is refreshed or reopened.
Copy node details from the info card, including inputs, outputs, and payload.
Highlight incoming or outgoing connections when hovering over or selecting a node.
Hide disconnected nodes with a toggle, to focus on the active network.
Show a node count by type in the filter menu and make type selection easier to clear.
Keyboard shortcuts for search, zoom reset, fit-to-view, and closing the graph.
Models and imports
Open the saved-model folder from the Model tab when the executor supports it.
Sort saved models by name, size, or last modified time.
Show file size and format in the saved-model dropdown.
Remember the last import offset and merge setting between sessions.
Add a cancel-import button that stops scheduling new parts while allowing in-flight work to finish.
Make export names and offsets easier to edit with clear/reset buttons and input validation.
Warn before overwriting or deleting a backup, with the filename shown in the confirmation.
Show export/import summaries with elapsed time, failed count, skipped count, and file size in one consistent format.
Settings and feedback
Reset settings to defaults without removing saved models.
Show whether file and clipboard features are available in a small capabilities/status section.
Copy errors and status messages to the clipboard for easier troubleshooting.
Add tooltips or short descriptions for less obvious toggles, especially merge mode and render limits.
]]
-- Helpers are methods on one namespace table: the chunk gets a single local slot
-- instead of one per helper, which keeps it under Roblox's 200-local register cap.
local NS = {}
NS.perf = {}
NS.lastError = nil
-- Weak refresh caches on NS cost no extra chunk registers.
NS.refreshInfoByPart = setmetatable({}, {__mode = "k"})
NS.noInsertedParts = setmetatable({}, {__mode = "k"})
NS.wireSigState = {count = 0, seq = nil}
NS.wirePorts = setmetatable({}, {__mode = "k"})
NS.wireLinksByKey = {}
NS.wireLinkList = {}
NS.wireLoopRunning = false
NS.wireModeWidth = nil
NS.wireSyncToken = 0
NS.wireSerial = 0
local HttpService = game:GetService("HttpService")
local SCRIPT_VERSION = "8"
-- Plain-text version number, mirrored in the Pastebin below. The editor tab
-- checks this in the background and reports when the published number is newer.
local VERSION_URL = "https://pastebin.com/raw/Kj7ktJZE"
function NS.parseVersionNumber(value)
    if type(value) == "number" then
        return value
    end
    if type(value) ~= "string" then
        return nil
    end
    local digits = value:match("(%d+)")
    return digits and tonumber(digits) or nil
end
-- VLib (Vaehz UI Library) inlined from
-- https://raw.githubusercontent.com/IcantAffordSynapse/vaehzlib/refs/heads/main/src.lua
-- Fetched 2026-11-28. Trimmed to the controls this script uses (window/tabs,
-- label, button, toggle, textbox, dropdown); no runtime HttpGet/loadstring.
local VLib = (function()
--[[
	Vaehz UI Library
	Pro of AI
]]
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
----------------------------------------------------------------------
-- Theme
----------------------------------------------------------------------
local Theme = {
	Background = Color3.fromRGB(16, 16, 16),
	Secondary  = Color3.fromRGB(27, 27, 27),
	Element    = Color3.fromRGB(34, 34, 34),
	ElementHover = Color3.fromRGB(42, 42, 42),
	Off        = Color3.fromRGB(55, 55, 55),
	Stroke     = Color3.fromRGB(171, 171, 171),
	Text       = Color3.fromRGB(255, 255, 255),
	SubText    = Color3.fromRGB(175, 175, 175),
	Accent     = Color3.fromRGB(100, 160, 255),
}
local BUILDER_ICONS = "rbxasset://LuaPackages/Packages/_Index/BuilderIcons/BuilderIcons/BuilderIcons.json"
local FONT_TITLE = Font.new("rbxasset://fonts/families/Jura.json", Enum.FontWeight.Bold)
local FONT_MAIN  = Font.new("rbxasset://fonts/families/Jura.json", Enum.FontWeight.Medium)
-- Icons are created dozens of times; cache the two FontFace objects instead
-- of rebuilding them for every tab/button/chevron.
local FONT_ICON      = Font.new(BUILDER_ICONS, Enum.FontWeight.Regular)
local FONT_ICON_BOLD = Font.new(BUILDER_ICONS, Enum.FontWeight.Bold)
local TI    = TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local TI_S  = TweenInfo.new(0.25, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
local STROKE_T = 0.83 -- matches the TopBar stroke
----------------------------------------------------------------------
-- Helpers
----------------------------------------------------------------------
-- Which palette slot does this colour come from? Elements are built with the
-- palette baked in, so the slot has to be recovered if a style switch is going
-- to find them again later.
local function themeSlotFor(color)
	if typeof(color) ~= "Color3" then
		return nil
	end
	for key, value in pairs(Theme) do
		if typeof(value) == "Color3" and value == color then
			return key
		end
	end
	return nil
end
local function create(class, props, children)
	local inst = Instance.new(class)
	for k, v in props do
		if k ~= "Parent" then inst[k] = v end
	end
	if children then
		for _, c in children do c.Parent = inst end
	end
	if props.Parent then inst.Parent = props.Parent end
	-- Remember the palette slots this element was painted from. Attribute names
	-- match what Library.UpdateTheme reads.
	if inst:IsA("GuiObject") then
		local bg = themeSlotFor(inst.BackgroundColor3)
		if bg then inst:SetAttribute("ElementColor", bg) end
		if inst:IsA("TextLabel") or inst:IsA("TextButton") or inst:IsA("TextBox") then
			local fg = themeSlotFor(inst.TextColor3)
			if fg then inst:SetAttribute("TextColor", fg) end
		end
	end
	return inst
end
local function corner(parent, r)
	return create("UICorner", { CornerRadius = UDim.new(0, r or 6), Parent = parent })
end
local function stroke(parent, color, trans, thick)
	local slot = themeSlotFor(color or Theme.Stroke)
	if slot and parent then
		parent:SetAttribute("StrokeColor", slot)
	end
	return create("UIStroke", {
		Color = color or Theme.Stroke,
		Transparency = trans or 0.5,
		Thickness = thick or 1,
		Parent = parent,
	})
end
-- UIShadow is a beta instance; guard so the lib never hard-errors if it's absent
local function addShadow(parent, blur, trans)
	local ok, shadow = pcall(function()
		return create("UIShadow", {
			BlurRadius = UDim.new(0, blur or 16),
			Transparency = trans or 0.5,
			Parent = parent,
		})
	end)
	return ok and shadow or nil
end
local function tween(obj, info, props)
	local t = TweenService:Create(obj, info or TI, props)
	t:Play()
	return t
end
local function icon(name, size, filled, color)
	return create("TextLabel", {
		BackgroundTransparency = 1,
		Text = name or "",
		FontFace = filled and FONT_ICON_BOLD or FONT_ICON,
		TextColor3 = color or Theme.Text,
		TextScaled = true,
		Size = UDim2.fromOffset(size or 18, size or 18),
	})
end
-- Draggable window via a handle
local function makeDraggable(frame, handle)
	local dragging, dragInput, startPos, startFramePos, dragEndConnection
	handle.InputBegan:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			startPos = inp.Position
			startFramePos = frame.Position
			-- Release the previous drag's Changed connection first; the old code
			-- left one connected on every drag, so long sessions accumulated them.
			if dragEndConnection then dragEndConnection:Disconnect() end
			dragEndConnection = inp.Changed:Connect(function()
				if inp.UserInputState == Enum.UserInputState.End then
					dragging = false
					if dragEndConnection then
						dragEndConnection:Disconnect()
						dragEndConnection = nil
					end
				end
			end)
		end
	end)
	handle.InputChanged:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch then
			dragInput = inp
		end
	end)
	UserInputService.InputChanged:Connect(function(inp)
		if inp == dragInput and dragging then
			local delta = inp.Position - startPos
			frame.Position = UDim2.new(
				startFramePos.X.Scale, startFramePos.X.Offset + delta.X,
				startFramePos.Y.Scale, startFramePos.Y.Offset + delta.Y)
		end
	end)
end
-- Edge/corner grab zones that resize a window by dragging. They live in the
-- ScreenGui (not the window) so the borders are never clipped and stay above
-- sibling UI while dragging.
local RESIZE_MIN = Vector2.new(480, 300)
local function makeResizable(frame, root)
	local camera = workspace.CurrentCamera
	local viewportSize = camera and camera.ViewportSize or Vector2.new(1280, 720)
	-- Follow camera changes (resolution switches, fullscreen) without restarting.
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
			local nextSize = camera.ViewportSize
			if nextSize.X > 0 and nextSize.Y > 0 then
				viewportSize = nextSize
			end
		end)
	end
	local minSize = Vector2.new(
		math.min(RESIZE_MIN.X, math.max(240, viewportSize.X - 40)),
		math.min(RESIZE_MIN.Y, math.max(180, viewportSize.Y - 40))
	)
	local resizing = false
	local startPos, startSize, startTopLeft, endConnection, activeEdge
	local sizeChanged
	local touchPanStart, touchPanelStart, dragPanDelta
	local resizeApi = {}
	local function resolveMaxSize()
		return Vector2.new(
			math.max(minSize.X, viewportSize.X - 16),
			math.max(minSize.Y, viewportSize.Y - 16)
		)
	end
	local function clampSize(size)
		local maxSize = resolveMaxSize()
		return Vector2.new(
			math.floor(math.clamp(size.X, minSize.X, maxSize.X)),
			math.floor(math.clamp(size.Y, minSize.Y, maxSize.Y))
		)
	end
	local function positionWithin(position, size, bounds)
		local screen = bounds or viewportSize
		return Vector2.new(
			math.clamp(position.X, 0, math.max(0, screen.X - size.X)),
			math.clamp(position.Y, 0, math.max(0, screen.Y - size.Y))
		)
	end
	-- Move the frame so its top-left lands on target after the size change that
	-- follows. Positions are written as offsets only: the frame is anchored at its
	-- centre, so writing AbsolutePosition directly would teleport it off screen.
	local function shiftTo(target, nextSize)
		local anchor = frame.AnchorPoint
		local current = frame.AbsolutePosition
		local currentSize = frame.AbsoluteSize
		local dx = target.X - current.X + anchor.X * (nextSize.X - currentSize.X)
		local dy = target.Y - current.Y + anchor.Y * (nextSize.Y - currentSize.Y)
		if math.abs(dx) < 0.5 and math.abs(dy) < 0.5 then
			return
		end
		local position = frame.Position
		frame.Position = UDim2.new(
			position.X.Scale, math.floor(position.X.Offset + dx),
			position.Y.Scale, math.floor(position.Y.Offset + dy)
		)
	end
	-- Resize about the current centre. Used by Window.SetSize and by drags.
	local function applySize(size)
		local nextSize = clampSize(size)
		local centre = frame.AbsolutePosition + frame.AbsoluteSize * 0.5
		shiftTo(positionWithin(centre - nextSize * 0.5, nextSize), nextSize)
		frame.Size = UDim2.fromOffset(nextSize.X, nextSize.Y)
		if sizeChanged then
			task.defer(sizeChanged, nextSize)
		end
	end
	resizeApi.applySize = applySize
	resizeApi.minSize = minSize
	-- Shrink back into view when the viewport itself gets smaller.
	root = root or game:GetService("CoreGui")
	root:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		local screen = root.AbsoluteSize
		if screen.X < 1 or screen.Y < 1 then
			return
		end
		local maxSize = Vector2.new(
			math.max(minSize.X, screen.X - 16),
			math.max(minSize.Y, screen.Y - 16)
		)
		local size = frame.AbsoluteSize
		local nextSize = Vector2.new(
			math.floor(math.min(size.X, maxSize.X)),
			math.floor(math.min(size.Y, maxSize.Y))
		)
		local target = positionWithin(frame.AbsolutePosition, nextSize, screen)
		shiftTo(target, nextSize)
		if nextSize ~= size then
			frame.Size = UDim2.fromOffset(nextSize.X, nextSize.Y)
			if sizeChanged then
				task.defer(sizeChanged, nextSize)
			end
		end
	end)
	local function addHandle(name, edge, anchor, cursor)
		-- Position from the same scale vector as AnchorPoint so each handle sits on
		-- its edge; the 3px nudge straddles the border so the outside half is
		-- grabbable too.
		local nudgeX = anchor.X == 0 and -3 or (anchor.X == 1 and 3 or 0)
		local nudgeY = anchor.Y == 0 and -3 or (anchor.Y == 1 and 3 or 0)
		local handle = create("TextButton", {
			Name = name,
			Text = "",
			AutoButtonColor = false,
			BackgroundTransparency = 1,
			AnchorPoint = anchor,
			Position = UDim2.new(anchor.X, nudgeX, anchor.Y, nudgeY),
			Size = UDim2.new(),
			BorderSizePixel = 0,
			ZIndex = 50,
			Parent = frame,
		})
		if cursor then
			pcall(function() handle.MouseIcon = cursor end)
		end
		-- Plain connections: the window's own buttons (tabs, text boxes) must not
		-- swallow a drag that starts on a resize edge.
		handle.InputBegan:Connect(function(input)
			if input.UserInputType ~= Enum.UserInputType.MouseButton1
				and input.UserInputType ~= Enum.UserInputType.Touch then
				return
			end
			if UserInputService.TouchEnabled and not UserInputService.MouseEnabled then
				if not handle.TouchPanActive then
					touchPanStart = input.Position
					touchPanelStart = frame.Position
					handle.TouchPanActive = true
				end
				return
			end
			resizing = true
			activeEdge = edge
			startPos = input.Position
			startSize = frame.AbsoluteSize
			startTopLeft = frame.AbsolutePosition
			if endConnection then endConnection:Disconnect() end
			endConnection = input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					resizing = false
					activeEdge = nil
					if endConnection then
						endConnection:Disconnect()
						endConnection = nil
					end
				end
			end)
		end)
		return handle
	end
	-- Grow the window from a drag: the edge opposite the handle stays put, so a
	-- corner drag expands towards the cursor instead of pushing the window
	-- across the screen (the frame is anchored at its centre).
	local function dragBy(edge, delta)
		local width = startSize.X + (edge.right and delta.X or 0) - (edge.left and delta.X or 0)
		local height = startSize.Y + (edge.bottom and delta.Y or 0) - (edge.top and delta.Y or 0)
		local nextSize = clampSize(Vector2.new(width, height))
		local target = Vector2.new(
			startTopLeft.X - (edge.left and (nextSize.X - startSize.X) or 0),
			startTopLeft.Y - (edge.top and (nextSize.Y - startSize.Y) or 0)
		)
		shiftTo(positionWithin(target, nextSize), nextSize)
		frame.Size = UDim2.fromOffset(nextSize.X, nextSize.Y)
		if sizeChanged then
			task.defer(sizeChanged, nextSize)
		end
	end
	UserInputService.InputChanged:Connect(function(input)
		if not resizing or not activeEdge then return end
		if input.UserInputType ~= Enum.UserInputType.MouseMovement
			and input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		if UserInputService.TouchEnabled and not UserInputService.MouseEnabled then
			if handle.TouchPanActive then
				dragPanDelta = input.Position - touchPanStart
				frame.Position = UDim2.new(
					touchPanelStart.X.Scale, touchPanelStart.X.Offset + dragPanDelta.X,
					touchPanelStart.Y.Scale, touchPanelStart.Y.Offset + dragPanDelta.Y)
				return
			end
		end
		dragBy(activeEdge, input.Position - startPos)
	end)
	local cursorPath = "rbxasset://textures/SystemCursors/"
	local diagonal = cursorPath .. "sizenwse.png"
	-- Handles are parented to the window and anchored in scale, so the window's
	-- own AnchorPoint (0.5, 0.5) cancels out and each handle sits on its edge.
	-- Deriving UDim2 offsets from AbsolutePosition would double-apply that.
	local handles = {
		left = addHandle("ResizeLeft", { left = true }, Vector2.new(0, 0.5), cursorPath .. "sizewe.png"),
		right = addHandle("ResizeRight", { right = true }, Vector2.new(1, 0.5), cursorPath .. "sizewe.png"),
		top = addHandle("ResizeTop", { top = true }, Vector2.new(0.5, 0), cursorPath .. "sizens.png"),
		bottom = addHandle("ResizeBottom", { bottom = true }, Vector2.new(0.5, 1), cursorPath .. "sizens.png"),
		bottomLeft = addHandle("ResizeBottomLeft", { left = true, bottom = true }, Vector2.new(0, 1), diagonal),
		bottomRight = addHandle("ResizeBottomRight", { right = true, bottom = true }, Vector2.new(1, 1), diagonal),
		topLeft = addHandle("ResizeTopLeft", { left = true, top = true }, Vector2.new(0, 0), diagonal),
		topRight = addHandle("ResizeTopRight", { right = true, top = true }, Vector2.new(1, 0), diagonal),
	}
	handles.left.Size = UDim2.new(0, 6, 1, -40)
	handles.right.Size = UDim2.new(0, 6, 1, -40)
	handles.top.Size = UDim2.new(1, -40, 0, 6)
	handles.bottom.Size = UDim2.new(1, -40, 0, 6)
	handles.bottomLeft.Size = UDim2.fromOffset(14, 14)
	handles.bottomRight.Size = UDim2.fromOffset(14, 14)
	handles.topLeft.Size = UDim2.fromOffset(14, 14)
	handles.topRight.Size = UDim2.fromOffset(14, 14)
	local function syncHandles()
		local visible = frame.Visible
		local screen = root.AbsoluteSize
		local inset = root.IgnoreGuiInset and 0 or 36
		local position = frame.AbsolutePosition
		local size = frame.AbsoluteSize
		-- Edges outside the screen cannot be grabbed, so hide those handles.
		handles.left.Visible = visible and position.X > 0
		handles.right.Visible = visible and position.X + size.X < screen.X
		handles.top.Visible = visible and position.Y > 0
		handles.topLeft.Visible = visible and position.X > 0 and position.Y > 0
		handles.topRight.Visible = visible and position.X + size.X < screen.X and position.Y > 0
		handles.bottom.Visible = visible and position.Y + size.Y < screen.Y + inset
		handles.bottomLeft.Visible = visible and position.X > 0 and position.Y + size.Y < screen.Y + inset
		handles.bottomRight.Visible = visible and position.X + size.X < screen.X
			and position.Y + size.Y < screen.Y + inset
	end
	resizeApi.onSizeChanged = function(callback) sizeChanged = callback end
	frame:GetPropertyChangedSignal("AbsolutePosition"):Connect(syncHandles)
	frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(syncHandles)
	frame:GetPropertyChangedSignal("Visible"):Connect(syncHandles)
	task.defer(syncHandles)
	return resizeApi
end
local function clamp(v, lo, hi)
	if v < lo then
		return lo
	elseif v > hi then
		return hi
	end
	return v
end
local function bindDrag(region, onUpdate)
	local dragging = false
	local function upd(inp)
		local ap, sz = region.AbsolutePosition, region.AbsoluteSize
		local ax = clamp((inp.Position.X - ap.X) / sz.X, 0, 1)
		local ay = clamp((inp.Position.Y - ap.Y) / sz.Y, 0, 1)
		onUpdate(ax, ay)
	end
	region.InputBegan:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
			dragging = true; upd(inp)
		end
	end)
	region.InputEnded:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)
	UserInputService.InputChanged:Connect(function(inp)
		if dragging and (inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch) then
			upd(inp)
		end
	end)
end
local function getGuiParent()
	if gethui then
		-- A destroyed executor container (client reinjected, GUI torn down) is
		-- still returned by gethui(); parenting into it would hide the whole UI.
		local ok, container = pcall(function()
			local hidden = gethui()
			return hidden.Parent ~= nil and hidden or nil
		end)
		if ok and container then
			return container
		end
	end
	local ok, cg = pcall(function()
		return (cloneref and cloneref(game:GetService("CoreGui"))) or game:GetService("CoreGui")
	end)
	return ok and cg or game:GetService("CoreGui")
end
----------------------------------------------------------------------
-- Library root
----------------------------------------------------------------------
local Library = {}
local ScreenGui = create("ScreenGui", {
	Name = "VaehzUI",
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = 999,
})
pcall(function() if syn and syn.protect_gui then syn.protect_gui(ScreenGui) end end)
ScreenGui.Parent = getGuiParent()
----------------------------------------------------------------------
-- Window
----------------------------------------------------------------------
function Library:CreateWindow(cfg)
	cfg = cfg or {}
	if cfg.Accent then Theme.Accent = cfg.Accent end
	-- Store resize state in a side table, not on the Frame: CoreGui rejects
	-- assigning new members to instances.
	local Window = { Tabs = {}, _current = nil }
	-- Plain Frame, not a CanvasGroup: rendering the whole window (and the
	-- editor text inside it) through a group canvas blurs small text.
	local BG = create("Frame", {
		Name = "Window",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		Size = UDim2.fromOffset(532, 410),
		BackgroundColor3 = Theme.Background,
		BackgroundTransparency = 0.05,
		BorderSizePixel = 0,
		Parent = ScreenGui,
	})
	corner(BG, 6)
	stroke(BG, Theme.Stroke, 0.5)
	addShadow(BG, 20, 0.5)
	-- Top bar
	local TopBar = create("Frame", {
		Name = "TopBar",
		BackgroundColor3 = Theme.Secondary,
		BackgroundTransparency = 0.05,
		Size = UDim2.new(1, 0, 0, 45),
		BorderSizePixel = 0,
		ZIndex = 5,
		Parent = BG,
	})
	TopBar:SetAttribute("ElementColor", "Secondary")
	stroke(TopBar, Theme.Stroke, STROKE_T)
	addShadow(TopBar, 10, 0.86)
	local titleLabel = create("TextLabel", {
		Name = "Title", Text = cfg.Title or "Lib Name",
		FontFace = FONT_TITLE, TextColor3 = Theme.Text, TextSize = 16,
		TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
		BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 16, 0.5, 0), Size = UDim2.new(1, -130, 0, 22),
		Parent = TopBar,
	})
	Window._title = titleLabel
	local function ctrlBtn(iconName, offsetX, hoverColor)
		local b = create("TextButton", {
			Text = "", AutoButtonColor = false, BackgroundColor3 = Theme.Element,
			BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, offsetX, 0.5, 0), Size = UDim2.fromOffset(26, 26),
			Parent = TopBar,
		})
		corner(b, 6)
		local ic = icon(iconName, 16, false, Theme.SubText)
		ic.AnchorPoint = Vector2.new(0.5, 0.5)
		ic.Position = UDim2.new(0.5, 0, 0.5, 0)
		ic.Parent = b
		b.MouseEnter:Connect(function()
			tween(b, TI, { BackgroundTransparency = 0 })
			tween(ic, TI, { TextColor3 = hoverColor or Theme.Text })
		end)
		b.MouseLeave:Connect(function()
			tween(b, TI, { BackgroundTransparency = 1 })
			tween(ic, TI, { TextColor3 = Theme.SubText })
		end)
		return b
	end
	-- Extra close handlers, so the window can hand its teardown to the script
	-- that owns it instead of only destroying its own ScreenGui.
	local closeHooks = {}
	local CloseBtn = ctrlBtn("x", -10, Color3.fromRGB(255, 90, 90))
	local MinBtn   = ctrlBtn("minus", -42, Theme.Text)
	-- Small minimized logo: shows the window title when minimized.
	local MiniLogo = create("TextButton", {
		Name = "MiniLogo", Text = cfg.Title or "Lib Name",
		AutoButtonColor = false, BackgroundTransparency = 1,
		FontFace = FONT_TITLE, TextColor3 = Theme.Text, TextSize = 16,
		Size = UDim2.new(1, 0, 1, 0),
		Parent = BG,
	})
	MiniLogo.Visible = false
	-- Body
	local Body = create("Frame", {
		Name = "Body", BackgroundTransparency = 1,
		Position = UDim2.new(0, 0, 0, 45), Size = UDim2.new(1, 0, 1, -45),
		Parent = BG,
	})
	-- Tab list (left)
	local TabList = create("ScrollingFrame", {
		Name = "TabList", BackgroundColor3 = Theme.Secondary, BackgroundTransparency = 0.2,
		BorderSizePixel = 0, Size = UDim2.new(0, 140, 1, 0),
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 3, ScrollBarImageColor3 = Theme.Stroke, ScrollBarImageTransparency = 0.5,
		Parent = Body,
	}, {
		create("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }),
		create("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }),
	})
	-- Content (right)
	local Content = create("Frame", {
		Name = "Content", BackgroundTransparency = 1,
		Position = UDim2.new(0, 141, 0, 0), Size = UDim2.new(1, -141, 1, 0),
		Parent = Body,
	})
	-- Divider between sidebar and content
	create("Frame", {
		Name = "SideDivider", BackgroundColor3 = Theme.Stroke, BackgroundTransparency = STROKE_T,
		BorderSizePixel = 0, Position = UDim2.new(0, 140, 0, 0), Size = UDim2.new(0, 1, 1, 0),
		ZIndex = 2, Parent = Body,
	})
	makeDraggable(BG, TopBar)
	-- The minimized strip is the logo button, so allow dragging it too.
	makeDraggable(BG, MiniLogo)
	-- Close / minimize
	CloseBtn.Activated:Connect(function()
		-- A handler that returns true has taken over, so the default vanish
		-- (which would leave the owner's connections and world objects alive)
		-- is skipped.
		local handled = false
		for _, handler in ipairs(closeHooks) do
			local ok, result = pcall(handler)
			if ok and result then
				handled = true
			end
		end
		if handled then
			return
		end
		tween(BG, TI, { BackgroundTransparency = 1, Size = UDim2.fromOffset(BG.AbsoluteSize.X, 0) })
		task.wait(0.18); ScreenGui:Destroy()
	end)
	local minimized = false
	-- Remember the last expanded size and place so restoring does not reset
	-- them to the default 532x410 in the middle of the screen.
	local lastExpandedSize = BG.Size
	local lastExpandedPos = BG.Position
	BG:GetPropertyChangedSignal("Size"):Connect(function()
		if not minimized and BG.Size.Y.Offset > 60 then
			lastExpandedSize = BG.Size
		end
	end)
	local function expandWindow()
		local t = tween(BG, TI_S, { Size = lastExpandedSize, Position = lastExpandedPos })
		-- Keep minimized true while the restore tween runs, so the size
		-- tracker does not save an intermediate size.
		t.Completed:Once(function()
			Body.Visible = true
			TopBar.Visible = true
			MiniLogo.Visible = false
			minimized = false
		end)
	end
	local function minimizeWindow()
		minimized = true
		-- Save the expanded size and place before the shrink tween.
		lastExpandedSize = BG.Size
		lastExpandedPos = BG.Position
		Body.Visible = false
		TopBar.Visible = false
		MiniLogo.Visible = true
		-- Dock the small strip at the top edge of the screen so it does not
		-- block the view in the middle.
		tween(BG, TI_S, {
			Size = UDim2.fromOffset(math.max(BG.AbsoluteSize.X, 532), 45),
			Position = UDim2.new(0.5, 0, 0, 30),
		})
	end
	MinBtn.Activated:Connect(function()
		if minimized then
			expandWindow()
		else
			minimizeWindow()
		end
	end)
	-- Clicking the minimized logo expands the window. A drag moves the strip
	-- instead of expanding it.
	local miniPressPos
	MiniLogo.InputBegan:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
			miniPressPos = BG.Position
		end
	end)
	MiniLogo.Activated:Connect(function()
		if miniPressPos and BG.Position ~= miniPressPos then
			miniPressPos = nil
			return
		end
		miniPressPos = nil
		expandWindow()
	end)
	-- Toggle visibility keybind (desktop)
	local hidden = false
	local function inputShouldToggle(inp)
		if inp.UserInputType == Enum.UserInputType.Keyboard then
			return inp.KeyCode == (cfg.ToggleKey or Enum.KeyCode.RightShift)
		end
		if not UserInputService.TouchEnabled or UserInputService.MouseEnabled then
			return false
		end
		return inp.UserInputType == Enum.UserInputType.Touch and r120TapTimer and r120TapTimer[inputTapCount] == r120TapStartTime
	end
	local r120TapTimer = {}
	local r120TapStartTime = 0
	local inputTapCount = 0
	UserInputService.InputBegan:Connect(function(inp, gp)
		if gp then return end
		if inputShouldToggle(inp) then
			hidden = not hidden
			BG.Visible = not hidden
			return
		end
		if UserInputService.TouchEnabled and not UserInputService.MouseEnabled then
			if inp.UserInputType == Enum.UserInputType.Touch then
				inputTapCount += 1
				r120TapTimer[inputTapCount] = tick()
				if inputTapCount == 1 then
					r120TapStartTime = tick()
				end
				local function clear()
					for k in pairs(r120TapTimer) do
						r120TapTimer[k] = nil
					end
					inputTapCount = 0
				end
				task.delay(0.12, clear)
			end
		end
		return
	end
	)
	----------------------------------------------------------------
	-- Tabs
	----------------------------------------------------------------
	function Window:CreateTab(tcfg)
		tcfg = tcfg or {}
		local Tab = { _order = 0 }
		local btn = create("TextButton", {
			Text = "", AutoButtonColor = false, BackgroundColor3 = Theme.Element,
			BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 34),
			Parent = TabList,
		})
		corner(btn, 6)
		local ic = icon(tcfg.Icon or "circle", 18, false, Theme.SubText)
		ic.AnchorPoint = Vector2.new(0, 0.5)
		ic.Position = UDim2.new(0, 8, 0.5, 0)
		ic.Parent = btn
		ic:SetAttribute("TextColor", "Accent")
		local nameLbl = create("TextLabel", {
			BackgroundTransparency = 1, Text = tcfg.Name or "Tab",
			FontFace = FONT_MAIN, TextColor3 = Theme.SubText, TextSize = 14,
			TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
			AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 34, 0.5, 0),
			Size = UDim2.new(1, -40, 1, 0), Parent = btn,
		})
		nameLbl:SetAttribute("TextColor", "Text")
		-- Frame rather than CanvasGroup: grouping the page rasterises the
		-- TextBox glyphs, which reads as blurry code at 12-13px.
		local pageWrap = create("Frame", {
			Name = "Page", BackgroundTransparency = 1, BorderSizePixel = 0,
			Size = UDim2.new(1, 0, 1, 0), Visible = false, ClipsDescendants = true,
			Parent = Content,
		})
		local page = create("ScrollingFrame", {
			BackgroundTransparency = 1, BorderSizePixel = 0,
			Size = UDim2.new(1, 0, 1, 0), CanvasSize = UDim2.new(),
			AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 3,
			ScrollBarImageColor3 = Theme.Stroke, ScrollBarImageTransparency = 0.5,
			Parent = pageWrap,
		}, {
			create("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
			create("UIPadding", {
				PaddingTop = UDim.new(0, 12), PaddingBottom = UDim.new(0, 12),
				PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12),
			}),
		})
		local function select()
			if Window._current == Tab then return end
			for _, t in Window.Tabs do
				if t ~= Tab then t._wrap.Visible = false end
				tween(t._btn, TI, { BackgroundTransparency = 1 })
				tween(t._icon, TI, { TextColor3 = Theme.SubText })
				tween(t._name, TI, { TextColor3 = Theme.SubText })
			end
			Window._current = Tab
			pageWrap.Visible = true
			pageWrap.Position = UDim2.new(0.04, 0, 0, 0)
			tween(pageWrap, TI_S, { Position = UDim2.new(0, 0, 0, 0) })
			tween(btn, TI, { BackgroundTransparency = 0 })
			tween(ic, TI, { TextColor3 = Theme.Accent })
			tween(nameLbl, TI, { TextColor3 = Theme.Text })
		end
		btn.MouseEnter:Connect(function()
			if not pageWrap.Visible then tween(btn, TI, { BackgroundTransparency = 0.6 }) end
		end)
		btn.MouseLeave:Connect(function()
			if not pageWrap.Visible then tween(btn, TI, { BackgroundTransparency = 1 }) end
		end)
		btn.Activated:Connect(select)
		Tab._btn, Tab._icon, Tab._name, Tab._page, Tab._wrap, Tab._select = btn, ic, nameLbl, page, pageWrap, select
		table.insert(Window.Tabs, Tab)
		if #Window.Tabs == 1 then select() end
		-- shared row factory
		local function newRow(height)
			Tab._order += 1
			local row = create("Frame", {
				BackgroundColor3 = Theme.Element, Size = UDim2.new(1, 0, 0, height or 34),
				LayoutOrder = Tab._order, BorderSizePixel = 0, Parent = page,
			})
			corner(row, 6)
			stroke(row, Theme.Stroke, STROKE_T)
			return row
		end
		------------------------------------------------------------
		-- 1. Label
		------------------------------------------------------------
		function Tab:CreateLabel(text)
			Tab._order += 1
			local row = create("Frame", {
				BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = Tab._order,
				BorderSizePixel = 0, Parent = page,
			})
			local lbl = create("TextLabel", {
				BackgroundTransparency = 1, Text = text or "Label",
				FontFace = FONT_MAIN, TextColor3 = Theme.SubText, TextSize = 13,
				TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true,
				AutomaticSize = Enum.AutomaticSize.Y, Size = UDim2.new(1, -8, 0, 0),
				Position = UDim2.new(0, 4, 0, 0), Parent = row,
			})
			create("UIPadding", { PaddingTop = UDim.new(0, 3), PaddingBottom = UDim.new(0, 3), Parent = row })
			return { Set = function(_, t) lbl.Text = t end, Instance = row }
		end
		------------------------------------------------------------
		-- 2. Button
		------------------------------------------------------------
		function Tab:CreateButton(bcfg)
			bcfg = bcfg or {}
			Tab._order += 1
			local btnEl = create("TextButton", {
				Text = "", AutoButtonColor = false, BackgroundColor3 = Theme.Element,
				Size = UDim2.new(1, 0, 0, 36), LayoutOrder = Tab._order, BorderSizePixel = 0, Parent = page,
			})
			corner(btnEl, 6); stroke(btnEl, Theme.Stroke, STROKE_T)
			btnEl:SetAttribute("ElementColor", "Element")
			btnEl:SetAttribute("StrokeColor", "Stroke")
			create("TextLabel", {
				BackgroundTransparency = 1, Text = bcfg.Name or "Button",
				FontFace = FONT_MAIN, TextColor3 = Theme.Text, TextSize = 14,
				Size = UDim2.new(1, 0, 1, 0), Parent = btnEl,
			})
			btnEl.MouseEnter:Connect(function() tween(btnEl, TI, { BackgroundColor3 = Theme.ElementHover }) end)
			btnEl.MouseLeave:Connect(function() tween(btnEl, TI, { BackgroundColor3 = Theme.Element }) end)
			btnEl.Activated:Connect(function()
				tween(btnEl, TI, { BackgroundColor3 = Theme.Accent })
				-- Do not hold the callback behind the press flash; schedule the
				-- reset and run the action immediately.
				task.delay(0.12, function()
					if btnEl.Parent then
						tween(btnEl, TI, { BackgroundColor3 = Theme.Element })
					end
				end)
				if bcfg.Callback then task.spawn(bcfg.Callback) end
			end)
			return { Instance = btnEl }
		end
		------------------------------------------------------------
		-- 3. Toggle
		------------------------------------------------------------
		function Tab:CreateToggle(tocfg)
			tocfg = tocfg or {}
			local state = tocfg.Default or false
			local row = newRow(36)
			local btnEl = create("TextButton", { Text = "", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, 0), Parent = row })
			create("TextLabel", {
				BackgroundTransparency = 1, Text = tocfg.Name or "Toggle",
				FontFace = FONT_MAIN, TextColor3 = Theme.Text, TextSize = 14,
				TextXAlignment = Enum.TextXAlignment.Left, AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, 10, 0.5, 0), Size = UDim2.new(1, -70, 1, 0), Parent = btnEl,
			})
			local track = create("Frame", {
				BackgroundColor3 = state and Theme.Accent or Theme.Off,
				AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0),
				Size = UDim2.fromOffset(40, 20), BorderSizePixel = 0, Parent = btnEl,
			})
			-- A toggle repaints its own track, so it only needs to know it has one.
			track:SetAttribute("ToggleTrack", true)
			corner(track, 10)
			local knob = create("Frame", {
				BackgroundColor3 = Theme.Text, AnchorPoint = Vector2.new(0, 0.5),
				Position = state and UDim2.new(1, -18, 0.5, 0) or UDim2.new(0, 2, 0.5, 0),
				Size = UDim2.fromOffset(16, 16), BorderSizePixel = 0, Parent = track,
			})
			corner(knob, 8)
			knob:SetAttribute("ElementColor", "Text")
			track:SetAttribute("ToggleShown", state == true)
			local api = {}
			function api:Set(v)
				state = v
				track:SetAttribute("ToggleShown", state == true)
				tween(track, TI, { BackgroundColor3 = state and Theme.Accent or Theme.Off })
				tween(knob, TI, { Position = state and UDim2.new(1, -18, 0.5, 0) or UDim2.new(0, 2, 0.5, 0) })
				if tocfg.Callback then task.spawn(tocfg.Callback, state) end
			end
			function api:Get() return state end
			btnEl.Activated:Connect(function() api:Set(not state) end)
			-- Do not fire the callback for the Default state. Callers already own
			-- that state, and startup would otherwise rebuild visuals and write
			-- the settings file several times while the window is still being built.
			api.Instance = row
			return api
		end
		------------------------------------------------------------
		-- Slider
		------------------------------------------------------------
		function Tab:CreateSlider(slcfg)
			slcfg = slcfg or {}
			local min, max = slcfg.Min or 0, slcfg.Max or 100
			local inc = slcfg.Increment or 1
			local value = clamp(slcfg.Default or min, min, max)
			local row = newRow(50)

			create("TextLabel", {
				BackgroundTransparency = 1, Text = slcfg.Name or "Slider",
				FontFace = FONT_MAIN, TextColor3 = Theme.Text, TextSize = 14,
				TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.new(0, 10, 0, 6),
				Size = UDim2.new(1, -70, 0, 16), Parent = row,
			})
			local valLbl = create("TextLabel", {
				BackgroundTransparency = 1, Text = tostring(value),
				FontFace = FONT_TITLE, TextColor3 = Theme.Accent, TextSize = 14,
				TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -10, 0, 6), Size = UDim2.new(0, 60, 0, 16), Parent = row,
			})
			local track = create("Frame", {
				BackgroundColor3 = Theme.Off, AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, 10, 1, -14), Size = UDim2.new(1, -20, 0, 6),
				BorderSizePixel = 0, Parent = row,
			})
			corner(track, 3)
			local fill = create("Frame", {
				BackgroundColor3 = Theme.Accent, Size = UDim2.new((value - min) / (max - min), 0, 1, 0),
				BorderSizePixel = 0, Parent = track,
			})
			corner(fill, 3)
			local knob = create("Frame", {
				BackgroundColor3 = Theme.Text, AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new((value - min) / (max - min), 0, 0.5, 0),
				Size = UDim2.fromOffset(14, 14), BorderSizePixel = 0, ZIndex = 2, Parent = track,
			})
			corner(knob, 7)

			local api = {}
			local function apply(alpha, fire)
				local raw = min + (max - min) * alpha
				value = clamp(math.floor(raw / inc + 0.5) * inc, min, max)
				local a = (max - min) == 0 and 0 or (value - min) / (max - min)
				fill.Size = UDim2.new(a, 0, 1, 0)
				knob.Position = UDim2.new(a, 0, 0.5, 0)
				valLbl.Text = tostring(value)
				if fire and slcfg.Callback then task.spawn(slcfg.Callback, value) end
			end
			bindDrag(track, function(ax) apply(ax, true) end)
			function api:Set(v) apply((clamp(v, min, max) - min) / (max - min), true) end
			function api:Get() return value end
			api.Instance = row
			return api
		end
		------------------------------------------------------------
		-- 4. Textbox
		------------------------------------------------------------
		function Tab:CreateTextbox(txcfg)
			txcfg = txcfg or {}
			local row = newRow(36)
			create("TextLabel", {
				BackgroundTransparency = 1, Text = txcfg.Name or "Textbox",
				FontFace = FONT_MAIN, TextColor3 = Theme.Text, TextSize = 14,
				TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Center,
				TextWrapped = true, AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, 10, 0.5, 0), Size = UDim2.new(0.4, -10, 1, 0), Parent = row,
			})
			-- wrapper hugs the textbox; textbox grows with text but is clamped so it can't overlap the label
			local boxWrap = create("Frame", {
				BackgroundColor3 = Theme.Secondary, AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.new(0, 0, 0, 24),
				AutomaticSize = Enum.AutomaticSize.X, ClipsDescendants = true,
				BorderSizePixel = 0, Parent = row,
			}, {
				create("UIPadding", { PaddingLeft = UDim.new(0, 7), PaddingRight = UDim.new(0, 7) }),
			})
			corner(boxWrap, 5)
			boxWrap:SetAttribute("ElementColor", "Secondary")
			local tbStroke = stroke(boxWrap, Theme.Stroke, STROKE_T)
			local tb = create("TextBox", {
				BackgroundTransparency = 1, Text = txcfg.Default or "",
				PlaceholderText = txcfg.Placeholder or "...", PlaceholderColor3 = Theme.SubText,
				FontFace = FONT_MAIN, TextColor3 = Theme.Text, TextSize = 13,
				ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Left,
				AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.new(0, 0, 1, 0), Parent = boxWrap,
			}, {
				create("UISizeConstraint", {
					MinSize = Vector2.new(txcfg.MinWidth or 56, 0),
					MaxSize = Vector2.new(txcfg.MaxWidth or 180, math.huge),
				}),
			})
			tb.Focused:Connect(function() tween(tbStroke, TI, { Color = Theme.Accent, Transparency = 0.2 }) end)
			tb.FocusLost:Connect(function()
				tween(tbStroke, TI, { Color = Theme.Stroke, Transparency = STROKE_T })
				if txcfg.Callback then task.spawn(txcfg.Callback, tb.Text) end
			end)
			return {
				Set = function(_, t) tb.Text = t end,
				Get = function() return tb.Text end,
				Instance = row,
			}
		end
		------------------------------------------------------------
		-- 5. Dropdown (single or multi, inline expand)
		------------------------------------------------------------
		function Tab:CreateDropdown(dcfg)
			dcfg = dcfg or {}
			local options = dcfg.Options or {}
			local multi = dcfg.Multi or false
			local selected = {}
			if dcfg.Default then
				if type(dcfg.Default) == "table" then
					for _, d in dcfg.Default do selected[d] = true end
				else selected[dcfg.Default] = true end
			end
			local row = newRow(36)
			row.ClipsDescendants = true
			local header = create("TextButton", { Text = "", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 36), Parent = row })
			create("TextLabel", {
				BackgroundTransparency = 1, Text = dcfg.Name or "Dropdown",
				FontFace = FONT_MAIN, TextColor3 = Theme.Text, TextSize = 14,
				TextXAlignment = Enum.TextXAlignment.Left, AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, 10, 0.5, 0), Size = UDim2.new(0.5, 0, 1, 0), Parent = header,
			})
			local valLbl = create("TextLabel", {
				BackgroundTransparency = 1, Text = "",
				FontFace = FONT_MAIN, TextColor3 = Theme.SubText, TextSize = 13,
				TextXAlignment = Enum.TextXAlignment.Right, TextTruncate = Enum.TextTruncate.AtEnd,
				AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -32, 0.5, 0),
				Size = UDim2.new(0.5, -8, 1, 0), Parent = header,
			})
			local chev = icon("chevron-down", 16, false, Theme.SubText)
			chev.AnchorPoint = Vector2.new(1, 0.5)
			chev.Position = UDim2.new(1, -10, 0.5, 0)
			chev.Parent = header
			local list = create("Frame", {
				BackgroundTransparency = 1, Position = UDim2.new(0, 0, 0, 36),
				Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
				Visible = false, Parent = row,
			}, {
				create("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }),
				create("UIPadding", { PaddingLeft = UDim.new(0,8), PaddingRight = UDim.new(0,8), PaddingBottom = UDim.new(0,8) }),
			})
			local function updateValLabel()
				local picked = {}
				for _, o in options do if selected[o] then table.insert(picked, o) end end
				valLbl.Text = #picked == 0 and "None" or table.concat(picked, ", ")
			end
			local api = {}
			local optionBtns = {}
			local function rebuild()
				for _, b in optionBtns do b.btn:Destroy() end
				table.clear(optionBtns)
				for i, opt in options do
					local ob = create("TextButton", {
						Text = "", AutoButtonColor = false, BackgroundColor3 = Theme.Secondary,
						Size = UDim2.new(1, 0, 0, 28), LayoutOrder = i, BorderSizePixel = 0, Parent = list,
					})
					corner(ob, 5)
					ob:SetAttribute("ElementColor", "Secondary")
					local txt = create("TextLabel", {
						BackgroundTransparency = 1, Text = opt, FontFace = FONT_MAIN,
						TextColor3 = selected[opt] and Theme.Accent or Theme.SubText, TextSize = 13,
						TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
						Position = UDim2.new(0, 8, 0, 0), Size = UDim2.new(1, -30, 1, 0), Parent = ob,
					})
					local check = icon("check", 14, false, Theme.Accent)
					check.AnchorPoint = Vector2.new(1, 0.5)
					check.Position = UDim2.new(1, -8, 0.5, 0)
					check.Visible = selected[opt] == true
					check.Parent = ob
					ob.MouseEnter:Connect(function() tween(ob, TI, { BackgroundColor3 = Theme.ElementHover }) end)
					ob.MouseLeave:Connect(function() tween(ob, TI, { BackgroundColor3 = Theme.Secondary }) end)
					ob.Activated:Connect(function()
						if multi then
							selected[opt] = not selected[opt]
						else
							table.clear(selected); selected[opt] = true
						end
						for _, b in optionBtns do
							local on = selected[b.opt] == true
							b.check.Visible = on
							tween(b.txt, TI, { TextColor3 = on and Theme.Accent or Theme.SubText })
						end
						updateValLabel()
						if dcfg.Callback then
							if multi then
								local out = {}
								for _, o in options do if selected[o] then table.insert(out, o) end end
								task.spawn(dcfg.Callback, out)
							else
								task.spawn(dcfg.Callback, opt)
							end
						end
						if not multi then
							task.wait(0.05)
							api._toggle(false)
						end
					end)
					table.insert(optionBtns, { btn = ob, opt = opt, txt = txt, check = check })
				end
				updateValLabel()
			end
			local function openHeight()
				local n = #options
				if n == 0 then return 44 end
				return 36 + (n * 28) + ((n - 1) * 2) + 8
			end
			local open = false
			function api._toggle(force)
				if force ~= nil then open = force else open = not open end
				if open then list.Visible = true end
				tween(row, TI_S, { Size = UDim2.new(1, 0, 0, open and openHeight() or 36) })
				tween(chev, TI, { Rotation = open and 180 or 0 })
				if not open then task.delay(0.12, function() if not open then list.Visible = false end end) end
			end
			header.Activated:Connect(function() api._toggle() end)
			function api:Refresh(newOpts)
				options = newOpts or options
				rebuild()
				if open then api._toggle(true) end
			end
			function api:Set(val)
				table.clear(selected)
				if type(val) == "table" then for _, x in val do selected[x] = true end
				else selected[val] = true end
				rebuild()
			end
			function api:Get()
				local out = {}
				for _, o in options do if selected[o] then table.insert(out, o) end end
				return multi and out or out[1]
			end
			api.Instance = row
			rebuild()
			return api
		end
		------------------------------------------------------------
		-- Sub-tabs: a strip inside the page that swaps which set of rows is
		-- visible. Each sub-tab is a page of its own, and the row factories are
		-- re-pointed at whichever one is showing, so code written for a tab
		-- keeps working after it is split up.
		------------------------------------------------------------
		function Tab:CreateSubTabs(defs)
			defs = defs or {}
			local strip = create("Frame", {
				BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 30),
				LayoutOrder = -1, Visible = false, Parent = page,
			})
			create("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 6), Parent = strip,
			})
			if Tab._subtabs then
				warn("MAS: this tab already has sub-tabs; only one strip per tab")
				return Tab._subtabs
			end
			local groups = {}
			local buttons = {}
			local current
			local function show(target)
				if current == target then return end
				current = target
				for _, g in ipairs(groups) do
					g.page.Visible = (g == target)
				end
				-- Move the page upvalue itself. Wrapping newRow was not enough:
				-- Tab:CreateLabel and Tab:CreateButton parent their element
				-- straight onto `page`, so every label and button built after
				-- this call piled onto the tab's base page while the sub-page
				-- stayed empty. Everything in this closure reads `page`, so
				-- assigning here re-points the whole set of factories.
				page = target.page
				for _, b in ipairs(buttons) do
					local on = b.group == target
					b.btn.BackgroundColor3 = on and Theme.Element or Theme.Secondary
					b.label.TextColor3 = on and Theme.Text or Theme.SubText
					b.rule.Visible = on
				end
			end
			for index, def in ipairs(defs) do
				local subPage = create("ScrollingFrame", {
					BackgroundTransparency = 1, BorderSizePixel = 0,
					Size = UDim2.new(1, 0, 1, -38), Position = UDim2.new(0, 0, 0, 38),
					CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
					ScrollBarThickness = 3, ScrollBarImageColor3 = Theme.Stroke,
					ScrollBarImageTransparency = 0.5, Visible = false, LayoutOrder = index,
					Parent = page,
				}, {
					create("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
					create("UIPadding", {
						PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 12),
						PaddingLeft = UDim.new(0, 0), PaddingRight = UDim.new(0, 0),
					}),
				})
				local group = { page = subPage, order = 0, def = def }
				groups[index] = group
				local btn = create("TextButton", {
					Text = "", AutoButtonColor = false, BackgroundColor3 = Theme.Secondary,
					Size = UDim2.new(0, 0, 0, 26), AutomaticSize = Enum.AutomaticSize.X,
					BorderSizePixel = 0, LayoutOrder = index, Parent = strip,
				})
				corner(btn, 6)
				btn:SetAttribute("ElementColor", "Secondary")
				create("UIPadding", {
					PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), Parent = btn,
				})
				local label = create("TextLabel", {
					BackgroundTransparency = 1, Text = def.Name or ("Tab " .. index),
					FontFace = FONT_MAIN, TextColor3 = Theme.SubText, TextSize = 13,
					Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, Parent = btn,
				})
				label:SetAttribute("TextColor", "SubText")
				-- A thin accent rule under the active sub-tab; the label colour alone is
				-- easy to miss at 13px against a dark strip.
				local rule = create("Frame", {
					BackgroundColor3 = Theme.Accent, BorderSizePixel = 0,
					Size = UDim2.new(1, -12, 0, 2), Position = UDim2.new(0, 6, 1, -3),
					Visible = false, Parent = btn,
				})
				rule:SetAttribute("ElementColor", "Accent")
				btn.Activated:Connect(function() show(group) end)
				buttons[index] = { btn = btn, label = label, rule = rule, group = group }
			end
			if #groups > 0 then
				strip.Visible = true
				show(groups[1])
			end
			local api = { Instance = strip }
			function api:Get()
				return current and current.def.Name or nil
			end
			function api:Select(name)
				for _, g in ipairs(groups) do
					if g.def.Name == name then
						show(g)
						return true
					end
				end
				return false
			end
			-- The active page, so a caller can parent things that are not rows.
			function api:Page()
				return current and current.page or page
			end
			Tab._subtabs = api
			return api
		end
		return Tab
	end
	-- Repaint every element whose colour came from the palette. Called after a UI
	-- style changes the theme; runtime colours (status labels, errors) carry no
	-- ElementColor attribute and are left alone.
	function Library.UpdateTheme(theme)
		theme = theme or Theme
		for _, obj in ipairs(ScreenGui:GetDescendants()) do
			local key = obj:GetAttribute("ElementColor")
			if type(key) == "string" then
				-- A toggle track keeps its own on/off colour; ask it to repaint.
				local color = theme[key]
				if typeof(color) == "Color3" then
					pcall(function() obj.BackgroundColor3 = color end)
				end
			end
			local strokeKey = obj:GetAttribute("StrokeColor")
			if type(strokeKey) == "string" and typeof(theme[strokeKey]) == "Color3" then
				local line = obj:FindFirstChildOfClass("UIStroke")
				if line then
					line.Color = theme[strokeKey]
				end
			end
			if obj:GetAttribute("ToggleTrack") and type(obj:GetAttribute("ToggleShown")) == "boolean" then
				pcall(function() obj.BackgroundColor3 = obj:GetAttribute("ToggleShown") and theme.Accent or theme.Off end)
			end
			-- Tab icons and names ease back to these, so refresh the resting colour.
			-- Only text-bearing instances carry TextColor3; gating on GuiObject (which
			-- includes Frame) used to throw "TextColor3 is not a valid member" and
			-- abort the whole repaint, leaving every later element unrepainted.
			local textKey = obj:GetAttribute("TextColor")
			if type(textKey) == "string" and typeof(theme[textKey]) == "Color3" and (obj:IsA("TextLabel") or obj:IsA("TextButton") or obj:IsA("TextBox")) then
				obj.TextColor3 = theme[textKey]
			end
			-- Icons drawn from frames copy their colour once, at paint time.
			if obj:GetAttribute("PaintedIcon") then
				local host = obj.Parent
				local color
				if host and (host:IsA("TextLabel") or host:IsA("TextButton") or host:IsA("TextBox")) then
					color = host.TextColor3
				end
				if host and typeof(color) == "Color3" then
					for _, shape in ipairs(obj:GetChildren()) do
						if shape:IsA("Frame") then
							shape.BackgroundColor3 = color
						end
					end
				end
			end
		end
	end
	local resizer = makeResizable(BG, ScreenGui)
	Window.Instance = BG
	Window.SetSize = function(_, size)
		resizer.applySize(size)
	end
	Window.OnSizeChanged = resizer.onSizeChanged
	Window.OnClose = function(handler)
		table.insert(closeHooks, handler)
	end
	return Window
end
-- The editor builds its own Instances, so expose the palette it should use.
Library.Theme = Theme
return Library
end)()
-- Re-running used to stack another full set of watchers, so every edit was
-- processed N times. Tear the previous copy down before building this one.
if type(getgenv) == "function" then
    local previousUnload = getgenv().MAS_CodeInterpreter_Unload
    if type(previousUnload) == "function" then
        pcall(previousUnload)
    end
end
-- A crashed or half-unloaded run can leave its window behind, which then looks
-- like the new build still shows the old version. Sweep every container.
do
    local containers = {
        game:GetService("Players").LocalPlayer:FindFirstChildOfClass("PlayerGui"),
        type(gethui) == "function" and gethui() or nil,
        game:GetService("CoreGui"),
    }
    for _, container in ipairs(containers) do
        if container then
            for _, gui in ipairs(container:GetChildren()) do
                if gui:IsA("ScreenGui") then
                    local ours = false
                    for _, descendant in ipairs(gui:GetDescendants()) do
                        if descendant:IsA("TextLabel")
                            and descendant.Text:match("^MAS Code Interpreter v") then
                            ours = true
                            break
                        end
                    end
                    if ours then
                        gui:Destroy()
                    end
                end
            end
        end
    end
end
local unloaded = false
-- Set by the editor's module loader so teardown can take LocalRequire back out
-- of the executor globals.
local editorModuleRestore = nil
-- Set by the editor so the logic graph can open generated text as a buffer.
local editorOpenText = nil
-- Validation lives inside the MaS branch, but unload is defined outside it, so
-- the camera/highlight teardown is handed out through this upvalue.
local focusCleanup
local trackedConnections = {}
local function track(connection)
    trackedConnections[#trackedConnections + 1] = connection
    return connection
end
-- Make a Server! (universe 5933739102, root place 17341382599) is the only
-- game this tool knows: its build remotes are what rebuild exported models.
-- Everywhere else the window is trimmed to the import tab and models are
-- rebuilt with local client parts instead.
local MAS_UNIVERSE_ID = 5933739102
local MAS_ROOT_PLACE_ID = 17341382599
local IS_MAS = game.GameId == MAS_UNIVERSE_ID or game.PlaceId == MAS_ROOT_PLACE_ID
-- ==========================================================================
-- Persistent settings. Keep this above the visual helpers so billboards and
-- wires read the loaded preferences from their first build, not only after the
-- Settings tab is opened.
-- ==========================================================================
local SETTINGS_FILE = "MAS_Code_Interpreter_settings.json"
local DEFAULT_SETTINGS = {
    renderDistance = 500,
    maxRendered = 200,
    showLabels = true,
    showWires = true,
    showSequencerWires = true,
    showClassId = true,
    wireAnimation = true,
    wireWidth = 0.08,
    labelScale = 1,
    labelBackgroundTransparency = 0.5,
    labelStyle = "Detailed",
    graphShowWires = true,
    graphAnimateBackground = true,
    graphRememberLayout = true,
    graphSnapToGrid = false,
    graphBackgroundTransparency = 0,
    graphLayout = nil,
    presence = true,
    joinCode = "",
    joinCodeJob = "",
    showBuildInfo = true,
    nearRadius = 220,
    uiStyle = "Default",
    uiCustom = "#5E73FF",
    autoReload = false,
    savedUrls = {},
}
local settings = {}
for key, value in pairs(DEFAULT_SETTINGS) do
    settings[key] = value
end
-- Label variants. Heights are in studs at scale 1; widths stay 4 studs so the
-- variants line up with each other in a build.
local LABEL_STYLES = {
    Detailed = { height = 1 },
    Compact = { height = 0.62 },
    Badge = { height = 1.28 },
    Minimal = { height = 0.55 },
}
local LABEL_STYLE_ORDER = { "Detailed", "Compact", "Badge", "Minimal" }
function NS.currentLabelStyle()
    local style = settings.labelStyle
    return LABEL_STYLES[style] and style or "Detailed"
end
local settingsStatus
local settingsLoadNote = "Using default settings."
function NS.clampSettingNumber(value, minimum, maximum, fallback)
    value = tonumber(value)
    if not value or value ~= value then
        return fallback
    end
    return math.min(maximum, math.max(minimum, value))
end
function NS.readBooleanSetting(value, fallback)
    if type(value) == "boolean" then
        return value
    end
    return fallback
end
-- A join code is the four characters the experience puts on its lobby screen
-- ("Make a Server!" shows 4C3P there). Roblox never hands the code to the
-- client, so it is read back off that panel; there is no way to set it by hand.
function NS.normalizeJoinCode(value)
    if type(value) ~= "string" then
        return ""
    end
    local cleaned = string.upper(value)
    cleaned = string.gsub(cleaned, "[^%u%d]", "")
    if #cleaned > 4 then
        cleaned = string.sub(cleaned, 1, 4)
    end
    return cleaned
end
function NS.isJoinCode(value)
    return type(value) == "string"
        and string.match(value, "^[%u%d][%u%d][%u%d][%u%d]$") ~= nil
        and string.match(value, "%u") ~= nil
end
function NS.loadSettings()
    if type(isfile) ~= "function" or type(readfile) ~= "function" then
        settingsLoadNote = "Executor has no file API; settings apply to this session only."
        return
    end
    local existsOk, exists = pcall(isfile, SETTINGS_FILE)
    if not existsOk or not exists then
        settingsLoadNote = "Using defaults. Changes save to " .. SETTINGS_FILE .. "."
        return
    end
    local readOk, raw = pcall(readfile, SETTINGS_FILE)
    if not readOk or type(raw) ~= "string" or raw == "" then
        settingsLoadNote = "Could not read " .. SETTINGS_FILE .. "; using defaults."
        return
    end
    local decodeOk, data = pcall(function()
        return HttpService:JSONDecode(raw)
    end)
    if not decodeOk or type(data) ~= "table" then
        settingsLoadNote = "Settings file is not valid JSON; using defaults."
        return
    end
    settings.renderDistance = NS.clampSettingNumber(data.renderDistance, 0, 1000000, DEFAULT_SETTINGS.renderDistance)
    settings.maxRendered = math.floor(NS.clampSettingNumber(data.maxRendered, 0, 1000000, DEFAULT_SETTINGS.maxRendered))
    settings.showLabels = NS.readBooleanSetting(data.showLabels, DEFAULT_SETTINGS.showLabels)
    settings.showWires = NS.readBooleanSetting(data.showWires, DEFAULT_SETTINGS.showWires)
    settings.showSequencerWires = NS.readBooleanSetting(data.showSequencerWires, DEFAULT_SETTINGS.showSequencerWires)
    settings.showClassId = NS.readBooleanSetting(data.showClassId, DEFAULT_SETTINGS.showClassId)
    settings.wireAnimation = NS.readBooleanSetting(data.wireAnimation, DEFAULT_SETTINGS.wireAnimation)
    settings.wireWidth = NS.clampSettingNumber(data.wireWidth, 0.01, 0.5, DEFAULT_SETTINGS.wireWidth)
    settings.labelScale = NS.clampSettingNumber(data.labelScale, 0.5, 2, DEFAULT_SETTINGS.labelScale)
    settings.labelBackgroundTransparency = NS.clampSettingNumber(
        data.labelBackgroundTransparency, 0, 1, DEFAULT_SETTINGS.labelBackgroundTransparency)
    settings.labelStyle = type(data.labelStyle) == "string" and LABEL_STYLES[data.labelStyle]
        and data.labelStyle or DEFAULT_SETTINGS.labelStyle
    settings.graphShowWires = NS.readBooleanSetting(data.graphShowWires, DEFAULT_SETTINGS.graphShowWires)
    settings.graphAnimateBackground = NS.readBooleanSetting(
        data.graphAnimateBackground, DEFAULT_SETTINGS.graphAnimateBackground)
    settings.graphRememberLayout = NS.readBooleanSetting(
        data.graphRememberLayout, DEFAULT_SETTINGS.graphRememberLayout)
    settings.graphBackgroundTransparency = NS.clampSettingNumber(
        data.graphBackgroundTransparency, 0, 0.85, DEFAULT_SETTINGS.graphBackgroundTransparency)
    settings.graphLayout = type(data.graphLayout) == "table" and data.graphLayout or nil
    settings.presence = NS.readBooleanSetting(data.presence, DEFAULT_SETTINGS.presence)
    settings.showBuildInfo = NS.readBooleanSetting(data.showBuildInfo, DEFAULT_SETTINGS.showBuildInfo)
    settings.nearRadius = NS.clampSettingNumber(data.nearRadius, 10, 2000, DEFAULT_SETTINGS.nearRadius)
    -- Unknown or missing style names fall back to the default palette below.
    settings.uiStyle = type(data.uiStyle) == "string" and data.uiStyle or DEFAULT_SETTINGS.uiStyle
    settings.autoReload = NS.readBooleanSetting(data.autoReload, DEFAULT_SETTINGS.autoReload)
    settings.savedUrls = {}
    if type(data.savedUrls) == "table" then
        for _, entry in ipairs(data.savedUrls) do
            if type(entry) == "string" and entry:lower():match("^https://") and #settings.savedUrls < 20 then
                settings.savedUrls[#settings.savedUrls + 1] = entry
            end
        end
    end
    -- A code is only true for the server it was read in, so it is dropped when
    -- the player lands somewhere new instead of mislabelling that server.
    local savedJoinCode = NS.normalizeJoinCode(data.joinCode)
    if NS.isJoinCode(savedJoinCode) and data.joinCodeJob == (game.JobId or "") then
        settings.joinCode = savedJoinCode
        settings.joinCodeJob = game.JobId or ""
    else
        settings.joinCode = ""
        settings.joinCodeJob = ""
    end
    settingsLoadNote = "Loaded settings from " .. SETTINGS_FILE .. "."
end
function NS.saveSettings(note)
    if type(writefile) ~= "function" then
        if settingsStatus then
            settingsStatus:Set((note or "Settings") .. " - session only (writefile unavailable).")
        end
        return false, "writefile unavailable"
    end
    local ok, writeError = pcall(function()
        return writefile(SETTINGS_FILE, HttpService:JSONEncode(settings))
    end)
    if settingsStatus then
        if ok then
            settingsStatus:Set((note or "Settings") .. " - saved to " .. SETTINGS_FILE .. ".")
        else
            settingsStatus:Set("Save failed: " .. tostring(writeError))
        end
    end
    return ok, writeError
end
NS.loadSettings()
-- ==========================================================================
-- Auto-reload: queue a small chunk that re-reads this script file and runs it
-- after a teleport, so the window comes back on the next server without a
-- manual re-execute. Some executors have no queue function, so every step is
-- guarded and returns a reason instead of throwing.
-- ==========================================================================
function NS.autoReloadFile()
    if type(readfile) ~= "function" then
        return nil
    end
    for _, path in ipairs({ "mas-code-interpreter-latest.lua", "mas.lua", "MAS_Code/mas-code-interpreter-latest.lua" }) do
        local ok, text = pcall(readfile, path)
        if ok and type(text) == "string" and #text > 0 then
            return path
        end
    end
    -- Some executors save the script under another name, for example
    -- mas-code-interpreter-latest_2.lua. Look through the workspace root and
    -- MAS_Code for a .lua/.luau file whose header names this script.
    if type(listfiles) ~= "function" then
        return nil
    end
    local seen = {}
    for _, folder in ipairs({ "", "MAS_Code" }) do
        local listed, items
        if folder == "" then
            listed, items = pcall(listfiles)
            if not listed or type(items) ~= "table" then
                listed, items = pcall(listfiles, "")
            end
        else
            listed, items = pcall(listfiles, folder)
        end
        if listed and type(items) == "table" then
            for _, item in ipairs(items) do
                if type(item) == "string" then
                    local lower = item:lower()
                    if (lower:match("%.lua$") or lower:match("%.luau$")) and not seen[lower] then
                        seen[lower] = true
                        local path = item
                        if folder ~= "" and not path:find("[/\\]") then
                            path = folder .. "/" .. path
                        end
                        local ok, text = pcall(readfile, path)
                        if ok and type(text) == "string"
                            and text:sub(1, 400):find("mas_code_interpreter.lua", 1, true) then
                            return path
                        end
                    end
                end
            end
        end
    end
    return nil
end
function NS.applyAutoReload()
    local queue = nil
    if type(queue_on_teleport) == "function" then
        queue = queue_on_teleport
    elseif type(queueonteleport) == "function" then
        queue = queueonteleport
    end
    if not queue then
        return false, "This executor has no queue_on_teleport, so auto-reload cannot be queued."
    end
    if not settings.autoReload then
        pcall(queue, "-- MAS auto-reload is off")
        return true, "Auto-reload off."
    end
    local path = NS.autoReloadFile()
    if not path then
        return false, "Auto-reload found no script file to read in the executor workspace."
    end
    local snippet = string.format(
        "local ok, s = pcall(readfile, %q); if ok and type(s) == 'string' and #s > 0 then local f = loadstring(s, 'mas'); if f then f() end end",
        path)
    local ok, err = pcall(queue, snippet)
    if not ok then
        return false, "Auto-reload could not be queued: " .. tostring(err)
    end
    return true, "Auto-reload on - runs again after teleport (" .. path .. ")."
end
-- ==========================================================================
-- UI styles
--
-- The whole window is painted from VLib.Theme, so a style is just a palette:
-- change the accent (and the greys around it) and every tab, toggle, text box,
-- drawn tab icon, build marker and editor surface follows. The editor keeps its
-- own greys, so the ones it reads from this table are re-applied live too.
-- Styles are picked in Settings -> UI style and stored with the settings.
-- ==========================================================================
local UI_STYLES = {
    Default = { label = "Default (blue)" },
    Custom = { label = "Custom (RGB)" },
    Ocean = {
        label = "Ocean (blue)",
        Accent = Color3.fromRGB(64, 156, 255),
        AccentText = Color3.fromRGB(255, 255, 255),
        Background = Color3.fromRGB(14, 18, 22),
        Secondary = Color3.fromRGB(24, 31, 38),
        Element = Color3.fromRGB(31, 40, 49),
        ElementHover = Color3.fromRGB(40, 51, 62),
        Off = Color3.fromRGB(51, 61, 72),
        Stroke = Color3.fromRGB(68, 82, 96),
        Text = Color3.fromRGB(238, 245, 252),
        SubText = Color3.fromRGB(168, 184, 200),
    },
    Orange = {
        label = "Orange",
        Accent = Color3.fromRGB(255, 150, 61),
        AccentText = Color3.fromRGB(20, 16, 13),
        Background = Color3.fromRGB(20, 16, 13),
        Secondary = Color3.fromRGB(29, 23, 18),
        Element = Color3.fromRGB(38, 30, 23),
        ElementHover = Color3.fromRGB(49, 38, 29),
        Off = Color3.fromRGB(59, 47, 36),
        Stroke = Color3.fromRGB(78, 62, 47),
        Text = Color3.fromRGB(255, 247, 240),
        SubText = Color3.fromRGB(199, 182, 167),
    },
        Red = {
        label = "Red",
        Accent = Color3.fromRGB(242, 74, 74),
        AccentText = Color3.fromRGB(255, 255, 255),
        Background = Color3.fromRGB(20, 13, 13),
        Secondary = Color3.fromRGB(30, 18, 18),
        Element = Color3.fromRGB(38, 25, 25),
        ElementHover = Color3.fromRGB(49, 32, 32),
        Off = Color3.fromRGB(58, 39, 39),
        Stroke = Color3.fromRGB(78, 52, 52),
        Text = Color3.fromRGB(255, 243, 243),
        SubText = Color3.fromRGB(198, 170, 170),
    },
    Peach = {
        label = "Peach",
        Accent = Color3.fromRGB(255, 160, 143),
        AccentText = Color3.fromRGB(40, 20, 17),
        Background = Color3.fromRGB(22, 17, 16),
        Secondary = Color3.fromRGB(33, 25, 24),
        Element = Color3.fromRGB(42, 32, 30),
        ElementHover = Color3.fromRGB(54, 41, 38),
        Off = Color3.fromRGB(64, 50, 47),
        Stroke = Color3.fromRGB(86, 68, 64),
        Text = Color3.fromRGB(255, 246, 243),
        SubText = Color3.fromRGB(206, 185, 180),
    },
    Mint = {
        label = "Mint",
        Accent = Color3.fromRGB(89, 222, 186),
        AccentText = Color3.fromRGB(16, 36, 30),
        Background = Color3.fromRGB(13, 19, 17),
        Secondary = Color3.fromRGB(20, 29, 26),
        Element = Color3.fromRGB(26, 38, 34),
        ElementHover = Color3.fromRGB(34, 49, 44),
        Off = Color3.fromRGB(44, 60, 54),
        Stroke = Color3.fromRGB(58, 79, 71),
        Text = Color3.fromRGB(240, 250, 247),
        SubText = Color3.fromRGB(164, 188, 180),
    },
    Violet = {
        label = "Violet",
        Accent = Color3.fromRGB(167, 139, 250),
        AccentText = Color3.fromRGB(17, 15, 23),
        Background = Color3.fromRGB(17, 15, 23),
        Secondary = Color3.fromRGB(26, 23, 34),
        Element = Color3.fromRGB(34, 30, 44),
        ElementHover = Color3.fromRGB(44, 39, 57),
        Off = Color3.fromRGB(54, 48, 69),
        Stroke = Color3.fromRGB(71, 63, 90),
        Text = Color3.fromRGB(246, 243, 255),
        SubText = Color3.fromRGB(185, 177, 206),
    },
    Gold = {
        label = "Gold",
        Accent = Color3.fromRGB(230, 191, 79),
        AccentText = Color3.fromRGB(36, 27, 6),
        Background = Color3.fromRGB(19, 17, 13),
        Secondary = Color3.fromRGB(28, 25, 19),
        Element = Color3.fromRGB(36, 32, 24),
        ElementHover = Color3.fromRGB(46, 41, 31),
        Off = Color3.fromRGB(56, 50, 38),
        Stroke = Color3.fromRGB(74, 66, 50),
        Text = Color3.fromRGB(252, 249, 240),
        SubText = Color3.fromRGB(192, 184, 164),
    },
    Mono = {
        label = "Mono",
        Accent = Color3.fromRGB(214, 214, 214),
        AccentText = Color3.fromRGB(16, 16, 16),
        Background = Color3.fromRGB(16, 16, 16),
        Secondary = Color3.fromRGB(25, 25, 25),
        Element = Color3.fromRGB(33, 33, 33),
        ElementHover = Color3.fromRGB(42, 42, 42),
        Off = Color3.fromRGB(52, 52, 52),
        Stroke = Color3.fromRGB(70, 70, 70),
        Text = Color3.fromRGB(245, 245, 245),
        SubText = Color3.fromRGB(170, 170, 170),
    },
    HighContrast = {
        label = "High contrast (accessibility)",
        Accent = Color3.fromRGB(255, 215, 0),
        AccentText = Color3.fromRGB(0, 0, 0),
        Background = Color3.fromRGB(0, 0, 0),
        Secondary = Color3.fromRGB(16, 16, 16),
        Element = Color3.fromRGB(32, 32, 32),
        ElementHover = Color3.fromRGB(48, 48, 48),
        Off = Color3.fromRGB(64, 64, 64),
        Stroke = Color3.fromRGB(255, 255, 255),
        Text = Color3.fromRGB(255, 255, 255),
        SubText = Color3.fromRGB(255, 255, 128),
    },
}
local UI_STYLE_ORDER = { "Default", "Custom", "Ocean", "Orange", "Red", "Peach", "Mint", "Violet", "Gold", "Mono", "HighContrast" }
local UI_STYLE_KEYS = {
    "Accent", "AccentText", "Background", "Secondary", "Element",
    "ElementHover", "Off", "Stroke", "Text", "SubText",
}
-- The library palette as it was before any style was applied, captured by the
-- first applyUiStyle call so Default can be restored exactly. A Live pair records
-- the colours currently on screen, so switching styles mid-session never mistakes
-- the previous style's colours for the defaults.
local uiBaseEditor = {}
local uiStyleApplied = false
-- A hover/accent shade one step lighter than the accent, so a red style hover
-- does not flash blue.
function NS.shadeColor(color, amount)
    if typeof(color) ~= "Color3" then
        return nil
    end
    return Color3.new(
        math.clamp(color.R + amount, 0, 1),
        math.clamp(color.G + amount, 0, 1),
        math.clamp(color.B + amount, 0, 1)
    )
end
-- Elements are built once with their colours baked in, so a style switch has to
-- repaint them. The window labels every element with an ElementColor attribute
-- and every element stroke with StrokeColor, which is what gets rewritten here;
-- text that changes colour by state (tab icons, toggles) reads VLib.Theme live
-- and is refreshed by VLib.UpdateTheme.
-- Forward declarations: applyUiStyle is defined before the window and the editor
-- are built, so it cannot close over their later `local` declarations (the later
-- `local Window` is the Auto Prompt window, and an undeclared EditorTheme read as
-- a nil global, which is what made a style change crash on .repaint).
local MainWindow
local EditorTheme
-- The accent colour is read by the hand-built panels (logic graph chrome, rich text
-- toolbars) long before the editor theme table exists, so it needs the same forward
-- declaration as EditorTheme; without it every ACCENT.R read is a nil-global index.
local ACCENT
-- Hand-built panels (Rich Text, custom accent) are not created through VLib, so
-- they paint from their own colour tables. Each registers a repaint callback here
-- and applyUiStyle runs them; the list has to exist before the panels are built,
-- which is why this sits next to the style helpers instead of at the window.
local styleRepaints = {}
-- Two snapshots, and they are NOT interchangeable:
--   *Base  - what the library shipped with, taken once, not by applyUiStyle but
--            the moment the palette is created (see the hook under UI_STYLE_KEYS,
--            which fires before any code that could exit early). It is what
--            "Default" restores.
--   *Live  - what is on screen right now, updated at the end of every switch. It is
--            what a partial style inherits from.
-- The old code had a single table filled "the first time applyUiStyle runs" and
-- used it for both jobs, so picking Ocean first made Ocean's blues the definition
-- of Default, and a later partial style fell back to those instead of inheriting
-- from the colours actually on screen.
local uiBaseTheme, uiLiveTheme = {}, {}
function NS.captureBasePalette()
    local theme = VLib and VLib.Theme
    if not theme then
        return
    end
    for _, key in ipairs(UI_STYLE_KEYS) do
        if typeof(theme[key]) == "Color3" then
            uiBaseTheme[key] = theme[key]
            uiLiveTheme[key] = theme[key]
        end
    end
    if EditorTheme then
        for key, value in pairs(EditorTheme) do
            if typeof(value) == "Color3" then
                uiBaseEditor[key] = value
            end
        end
    end
end
if VLib and VLib.Theme then
    NS.captureBasePalette()
end
-- The editor palette is built later than the library one, so its "shipped" snapshot
-- is taken on first sight instead. Called before the saved style is applied, which is
-- the only moment EditorTheme is still guaranteed to hold the colours from the file.
function NS.captureEditorBase()
    if not EditorTheme or next(uiBaseEditor) ~= nil then
        return
    end
    for key, value in pairs(EditorTheme) do
        if typeof(value) == "Color3" then
            uiBaseEditor[key] = value
        end
    end
end
-- Custom style: one accent colour in, a whole palette out. The greys keep the
-- accent's hue at a low saturation, so a red accent yields warm charcoal rather
-- than the flat greys a fixed table would give it.
function NS.customPalette(hex)
    local accent = Color3.fromHex(type(hex) == "string" and hex or "#5E73FF")
    local hue, saturation = Color3.toHSV(accent)
    -- White, grey and black have no hue. Roblox returns hue 0 for them, and
    -- hue 0 is red. Use neutral greys when the accent has no saturation so a
    -- pure white accent does not turn the whole theme red.
    hue = hue or 0
    local tinted = saturation > 0.001
    local toneHue = tinted and hue or 0
    local function tone(value, toneSaturation)
        return Color3.fromHSV(toneHue, tinted and toneSaturation or 0, value)
    end
    local luminance = 0.299 * accent.R + 0.587 * accent.G + 0.114 * accent.B
    return {
        label = "Custom (RGB)",
        Accent = accent,
        AccentText = luminance > 0.62 and Color3.fromRGB(14, 14, 18) or Color3.fromRGB(255, 255, 255),
        Background = tone(0.09, 0.35),
        Secondary = tone(0.14, 0.30),
        Element = tone(0.19, 0.26),
        ElementHover = tone(0.24, 0.24),
        Off = tone(0.30, 0.20),
        Stroke = tone(0.38, 0.16),
        Text = tone(0.97, 0.05),
        SubText = tone(0.72, 0.10),
    }
end
function NS.applyUiStyle(name)
    local style = UI_STYLES[name] and name or "Default"
    if style == "Custom" then
        UI_STYLES.Custom = NS.customPalette(settings.uiCustom)
    end
    local palette = UI_STYLES[style]
    settings.uiStyle = style
    local theme = VLib and VLib.Theme
    if not theme then
        return style
    end
    -- Normally seeded when the palette was created; this keeps the snapshots alive
    -- if applyUiStyle somehow runs first.
    if next(uiBaseTheme) == nil then
        NS.captureBasePalette()
    end
    -- Default restores the shipped palette; every other style overrides it. A slot
    -- a style leaves out inherits from what is on screen now, not from the defaults,
    -- so a partial style layers onto the current look instead of reverting to black.
    local source = (style == "Default") and uiBaseTheme or palette
    for _, key in ipairs(UI_STYLE_KEYS) do
        local value = source[key]
        if typeof(value) ~= "Color3" then
            value = uiLiveTheme[key] or uiBaseTheme[key]
        end
        if typeof(value) == "Color3" then
            theme[key] = value
        end
    end
    for _, key in ipairs(UI_STYLE_KEYS) do
        if typeof(theme[key]) == "Color3" then
            uiLiveTheme[key] = theme[key]
        end
    end
    -- Shades the editor needs but the library has no slot for.
    theme.AccentHover = NS.shadeColor(theme.Accent, 0.09) or theme.ElementHover
    theme.AccentGlow = NS.shadeColor(theme.Accent, 0.2) or theme.Accent
    -- AccentText is what sits ON the accent (dropdown option rows, the active tab
    -- pill). It is not one of the palette slots the loop above resets, so it has to
    -- be re-derived from the style being applied; leaving it as "whatever the last
    -- light style set" left near-black text on a bright accent after switching.
    theme.AccentText = ((style ~= "Default") and palette.AccentText)
        or uiBaseTheme.AccentText or theme.AccentText or theme.Text
    theme.ElementText = theme.AccentText
    if EditorTheme then
        if style == "Default" then
            NS.captureEditorBase()
        end
        -- The editor has no "shipped" snapshot until its tab has been built, so a
        -- Default switch before that falls back to the library defaults instead of
        -- leaving the previous style's colours in the editor.
        local fromTheme = {
            PanelBg = theme.Background,
            PanelSoft = theme.Secondary,
            EditorBg = theme.Background,
            SidebarBg = theme.Secondary,
            GutterBg = theme.Secondary,
            Element = theme.Element,
            ElementHover = theme.ElementHover,
            Border = theme.Stroke,
            Text = theme.Text,
            Muted = theme.SubText,
            Accent = theme.Accent,
        }
        local editorSource
        if style == "Default" then
            editorSource = next(uiBaseEditor) ~= nil and uiBaseEditor or fromTheme
        else
            editorSource = fromTheme
        end
        for key, value in pairs(editorSource) do
            if typeof(value) == "Color3" then
                EditorTheme[key] = value
            end
        end
    end
    local gui = MainWindow and MainWindow.Instance
    if gui then
        -- VLib tags the colours it baked in with attributes, so only those
        -- elements are rewritten; runtime colours (status text, warnings) stay.
        if type(VLib.UpdateTheme) == "function" then
            local utOk, utErr = pcall(VLib.UpdateTheme, theme)
            if not utOk then warn("VLib.UpdateTheme failed: " .. tostring(utErr)) end
        end
        -- The editor keeps its palette in EditorTheme and relayouts on demand.
        if EditorTheme and type(EditorTheme.repaint) == "function" then
            local erOk, erErr = pcall(EditorTheme.repaint)
            if not erOk then warn("EditorTheme.repaint failed: " .. tostring(erErr)) end
        end
        -- Panels built by hand (Rich Text, accent picker) repaint themselves.
        for _, repaint in ipairs(styleRepaints) do
            local rpOk, rpErr = pcall(repaint)
            if not rpOk then warn("style repaint failed: " .. tostring(rpErr)) end
        end
    end
    uiStyleApplied = true
    return style
end
-- Snippet and helper buttons built outside VLib bake their own greens/reds in;
-- expose the accent so they can be re-derived when a style changes.
function NS.accentColor()
    return (VLib.Theme and VLib.Theme.Accent) or Color3.fromRGB(100, 160, 255)
end
-- ==========================================================================
-- Live presence: the Users tab lists copies of this script running right now.
-- ntfy.sh is a public pub/sub relay, so a heartbeat needs no account and no
-- server of our own: every copy publishes one small JSON line and reads the
-- last few minutes back. Only display name, user id, place and server id are
-- sent, and Settings can switch the whole thing off (then nothing is sent).
-- ==========================================================================
local PRESENCE_TOPIC = "https://ntfy.sh/mas-code-interpreter-users-6b1e4d9a"
local PRESENCE_HEARTBEAT = 90
local PRESENCE_WINDOW = 240
-- The Users tab refreshes itself every 20 seconds, always on (no switch).
local PRESENCE_POLL_EVERY = 20
-- A spammer can invent any number of user ids; the list stops growing here so
-- a flood cannot bury the real people or stall the tab.
local PRESENCE_MAX_ENTRIES = 200
local presencePlayer = game:GetService("Players").LocalPlayer
local presence = {
    entries = {},
    status = "starting",
    running = false,
    cooldown = 0,
    nextPublish = 0,
    nextPoll = 0,
    lastError = "",
    left = false,
    onUpdate = nil,
}
-- Executors name the request function differently, and some only expose
-- game:HttpGet, which is enough to read the list but not to publish.
function NS.presenceHttp(opts)
    if type(request) == "function" then
        local ok, res = pcall(request, opts)
        if ok and type(res) == "table" then
            return true, res
        end
    end
    if type(http_request) == "function" then
        local ok, res = pcall(http_request, opts)
        if ok and type(res) == "table" then
            return true, res
        end
    end
    if opts.Method == "GET" then
        local body = NS.httpGetText(opts.Url)
        if type(body) == "string" and body ~= "" then
            return true, { StatusCode = 200, Body = body }
        end
    end
    return false, nil
end
-- game:HttpGet / HttpGetAsync can be a colon method or a plain wrapper in some
-- executors, and reading the property can throw. Read it and call it safely.
function NS.httpGetFunction()
    local ok, fn = pcall(function()
        return game.HttpGet or game.HttpGetAsync
    end)
    if ok and type(fn) == "function" then
        return fn
    end
    return nil
end
function NS.httpGetText(url)
    local fn = NS.httpGetFunction()
    if not fn then
        return nil, "this executor does not expose game:HttpGet"
    end
    local ok, body = pcall(fn, game, url)
    if ok and type(body) == "string" then
        return body
    end
    local firstError = ok and "the request returned no text" or tostring(body)
    local secondOk, secondBody = pcall(fn, url)
    if secondOk and type(secondBody) == "string" then
        return secondBody
    end
    if secondOk then
        return nil, firstError
    end
    return nil, firstError .. " / " .. tostring(secondBody)
end
--- The saved join code only describes the server it was read in.
function NS.joinCodeForThisServer()
    if not NS.isJoinCode(settings.joinCode) or settings.joinCodeJob ~= (game.JobId or "") then
        return ""
    end
    return settings.joinCode
end
function NS.presencePublish()
    if not settings.presence then
        presence.status = "off"
        return
    end
    if os.time() < presence.cooldown then
        presence.status = "limited"
        return
    end
    local encodeOk, body = pcall(function()
        return HttpService:JSONEncode({
            u = presencePlayer.UserId,
            n = presencePlayer.DisplayName or presencePlayer.Name,
            a = presencePlayer.Name,
            p = game.PlaceId,
            g = game.Name,
            j = game.JobId or "",
            t = os.time(),
            v = SCRIPT_VERSION,
            c = IS_MAS and NS.joinCodeForThisServer() or "",
        })
    end)
    if not encodeOk then
        presence.status = "offline"
        presence.lastError = "could not encode presence"
        return
    end
    local ok, res = NS.presenceHttp({
        Url = PRESENCE_TOPIC,
        Method = "POST",
        Body = body,
        Headers = { ["Content-Type"] = "text/plain" },
    })
    if not ok or type(res) ~= "table" then
        presence.status = "offline"
        presence.lastError = "relay unreachable"
        return
    end
    local code = tonumber(res.StatusCode) or 0
    if code == 200 or code == 201 then
        presence.status = "live"
        presence.lastError = ""
        presence.left = false
        -- Show yourself at once instead of waiting for the next poll.
        presence.entries[presencePlayer.UserId] = {
            user = presencePlayer.UserId,
            name = presencePlayer.DisplayName or presencePlayer.Name,
            userName = presencePlayer.Name,
            place = game.PlaceId,
            placeName = game.Name,
            job = game.JobId or "",
            version = SCRIPT_VERSION,
            joinCode = NS.joinCodeForThisServer(),
            time = os.time(),
        }
    elseif code == 429 then
        -- ntfy allows 250 messages a day per visitor: back off instead of
        -- hammering the relay for the rest of the session.
        presence.cooldown = os.time() + 600
        presence.status = "limited"
        presence.lastError = "relay daily limit"
    else
        presence.status = "offline"
        presence.lastError = "relay returned " .. tostring(code)
    end
end
--- Tell the relay this copy is gone so other copies drop it on their next poll
--- instead of waiting for the four minute heartbeat window to expire.
function NS.presenceLeave()
    if not presence.running or presence.left then
        return
    end
    if os.time() < presence.cooldown then
        return
    end
    presence.left = true
    local encodeOk, body = pcall(function()
        return HttpService:JSONEncode({
            u = presencePlayer.UserId,
            x = true,
            j = game.JobId or "",
            t = os.time(),
            v = SCRIPT_VERSION,
        })
    end)
    if not encodeOk then
        return
    end
    local ok, res = NS.presenceHttp({
        Url = PRESENCE_TOPIC,
        Method = "POST",
        Body = body,
        Headers = { ["Content-Type"] = "text/plain" },
    })
    if ok and type(res) == "table" and tonumber(res.StatusCode) == 429 then
        presence.cooldown = os.time() + 600
    end
end
function NS.presencePoll()
    local ok, res = NS.presenceHttp({
        Url = PRESENCE_TOPIC .. "/json?poll=1&since=" .. tostring(PRESENCE_WINDOW) .. "s",
        Method = "GET",
    })
    if not ok or type(res) ~= "table" then
        presence.status = "offline"
        presence.lastError = "relay unreachable"
        return
    end
    local code = tonumber(res.StatusCode) or 0
    if code ~= 200 then
        presence.status = "offline"
        presence.lastError = "relay returned " .. tostring(code)
        return
    end
    local now = os.time()
    local latest = {}
    local accepted = 0
    for line in tostring(res.Body or ""):gmatch("[^\r\n]+") do
        local lineOk, event = pcall(HttpService.JSONDecode, HttpService, line)
        if lineOk and type(event) == "table" and (event.event == nil or event.event == "message") then
            local entryOk, data = pcall(HttpService.JSONDecode, HttpService, tostring(event.message or ""))
            local userId = entryOk and type(data) == "table" and tonumber(data.u) or nil
            if userId then
                local stamp = tonumber(event.time) or tonumber(data.t) or now
                if stamp >= now - PRESENCE_WINDOW and stamp <= now + 120 then
                    local previous = latest[userId]
                    if not previous and accepted >= PRESENCE_MAX_ENTRIES then
                        -- Ignore ids past the cap instead of growing the table;
                        -- a real copy is refreshed by its own next heartbeat.
                    elseif not previous or previous.time <= stamp then
                        if not previous then
                            accepted = accepted + 1
                        end
                        if data.x == true or data.x == 1 or data.x == "1" then
                            -- A copy that closed the script or left the game says
                            -- goodbye, so remove it now instead of waiting for
                            -- its last heartbeat to age out.
                            latest[userId] = { time = stamp, leaving = true }
                        else
                            local joinCode = NS.normalizeJoinCode(data.c)
                            latest[userId] = {
                                user = userId,
                                joinCode = NS.isJoinCode(joinCode) and joinCode or "",
                                name = tostring(data.n or data.a or ("user " .. tostring(userId))),
                                userName = tostring(data.a or ""),
                                place = tonumber(data.p) or 0,
                                placeName = tostring(data.g or ""),
                                job = tostring(data.j or ""),
                                version = tostring(data.v or ""),
                                time = stamp,
                            }
                        end
                    end
                end
            end
        end
    end
    local found = {}
    for userId, entry in pairs(latest) do
        if not entry.leaving then
            found[userId] = entry
        end
    end
    -- Keep the previous list when a poll comes back empty right after a failed
    -- one, so a single dropped request does not blank the tab.
    if next(found) == nil and presence.status ~= "live" and next(presence.entries) ~= nil then
        return
    end
    presence.entries = found
    if presence.status ~= "limited" then
        presence.status = "live"
    end
end
function presence.list()
    local now = os.time()
    local selfJob = game.JobId or ""
    local items = {}
    for _, entry in pairs(presence.entries) do
        if now - entry.time <= PRESENCE_WINDOW then
            local isSelf = entry.user == presencePlayer.UserId
            local inServer = selfJob ~= "" and entry.job == selfJob and entry.place == game.PlaceId
            -- A same-server copy is only listed while that player is really in
            -- this server. PlayerRemoving fires here when they leave, so the
            -- row goes away at once instead of waiting for the relay to age it
            -- out. Other servers still rely on the leave message and window.
            if inServer and not isSelf
                and game:GetService("Players"):GetPlayerByUserId(entry.user) == nil then
                entry = nil
            end
            if entry then
                local joinCode = entry.joinCode or ""
                -- Our own heartbeat can trail the code we just set, and a copy in
                -- this server sees the same lobby panel, so the local value wins
                -- for everything that is in this server.
                if isSelf or inServer then
                    local ownCode = NS.joinCodeForThisServer()
                    if ownCode ~= "" then
                        joinCode = ownCode
                    end
                end
                items[#items + 1] = {
                    entry = entry,
                    self = isSelf,
                    inServer = inServer,
                    joinCode = NS.isJoinCode(joinCode) and joinCode or "",
                }
            end
        end
    end
    table.sort(items, function(a, b)
        if a.self ~= b.self then
            return a.self
        end
        if a.inServer ~= b.inServer then
            return a.inServer
        end
        return tostring(a.entry.name):lower() < tostring(b.entry.name):lower()
    end)
    return items
end
-- The join code belongs to the experience, not to Roblox: there is no API for
-- it, and the server only shows it on the lobby panel. That panel is on screen
-- though, and these panels all draw the code the same way - four one character
-- labels in a row, or a single four character label, under a fieldset titled
-- "code". Reading it back keeps the feature working without asking anything of
-- the player, and typing it in covers the panels that are closed or different.
-- Only text objects have a Text property. Reading .Text on a Frame throws,
-- and the join-code scan walks every PlayerGui descendant every 3 seconds,
-- so a failed pcall per Frame made the game hitch on every scan.
local GUI_TEXT_CLASS = { TextLabel = true, TextButton = true, TextBox = true }
function NS.guiText(instance)
    if not GUI_TEXT_CLASS[instance.ClassName] then
        return nil
    end
    local ok, value = pcall(function()
        return instance.Text
    end)
    if ok and type(value) == "string" then
        return value
    end
    return nil
end
function NS.mentionsCode(text)
    return type(text) == "string"
        and #text < 80
        and string.find(string.lower(text), "code", 1, true) ~= nil
end
-- A join code sits under the word "code" (a fieldset title, the frame name, a
-- hint label); any other one character label is a close button or a keybinding.
-- The highest such ancestor within reach is the group a code belongs to.
function NS.codeAnchor(instance)
    local node = instance
    local anchor = nil
    for _ = 1, 6 do
        if not node or node == game or node.ClassName == "PlayerGui" then
            break
        end
        if NS.mentionsCode(node.Name) or NS.mentionsCode(NS.guiText(node)) then
            anchor = node
        else
            for _, child in ipairs(node:GetChildren()) do
                if NS.mentionsCode(NS.guiText(child)) then
                    anchor = node
                    break
                end
            end
        end
        node = node.Parent
    end
    return anchor
end
-- Panels keep a hidden copy of the row to clone, so only labels that are on
-- screen count towards a code.
function NS.visibleInTree(instance)
    local node = instance
    for _ = 1, 12 do
        if not node or node == game or node.ClassName == "PlayerGui" then
            return true
        end
        local ok, visible = pcall(function()
            return node.Visible
        end)
        if ok and visible == false then
            return false
        end
        node = node.Parent
    end
    return true
end
-- Codes are drawn either as four one character labels (sometimes one per
-- wrapper frame, in a grid) or as one label spelling all four characters.
function NS.lineCode(labels, vertical)
    if #labels ~= 4 then
        return nil
    end
    table.sort(labels, function(a, b)
        if vertical then
            return a.AbsolutePosition.Y < b.AbsolutePosition.Y
        end
        return a.AbsolutePosition.X < b.AbsolutePosition.X
    end)
    local code = ""
    for index = 1, 4 do
        code = code .. (NS.guiText(labels[index]) or "")
    end
    if NS.isJoinCode(code) then
        return code
    end
    return nil
end
-- Codes are drawn either as four one character labels (sometimes one per
-- wrapper frame, in a grid) or as one label spelling all four characters.
-- The panel is read whether or not it is on screen, so the code is picked up
-- the moment the game fills it in, with no button to press.
function NS.scanJoinCode(nodes)
    local groups = {}
    for _, node in ipairs(nodes) do
        local text = NS.guiText(node)
        if text and string.match(text, "^[%u%d]$") then
            local anchor = NS.codeAnchor(node)
            if anchor then
                groups[anchor] = groups[anchor] or {}
                table.insert(groups[anchor], node)
            end
        end
    end
    local fallback = nil
    local function consider(line, vertical)
        local code = NS.lineCode(line, vertical)
        if not code then
            return nil
        end
        if NS.visibleInTree(line[1]) then
            return code
        end
        fallback = fallback or code
        return nil
    end
    for _, labels in pairs(groups) do
        if #labels >= 4 then
            local rows, columns = {}, {}
            for _, label in ipairs(labels) do
                local position = label.AbsolutePosition
                local y = math.floor(position.Y / 4 + 0.5)
                local x = math.floor(position.X / 4 + 0.5)
                rows[y] = rows[y] or {}
                columns[x] = columns[x] or {}
                table.insert(rows[y], label)
                table.insert(columns[x], label)
            end
            for _, line in pairs(rows) do
                local code = consider(line, false)
                if code then
                    return code
                end
            end
            for _, line in pairs(columns) do
                local code = consider(line, true)
                if code then
                    return code
                end
            end
        end
    end
    if fallback then
        return fallback
    end
    for _, node in ipairs(nodes) do
        local text = NS.guiText(node)
        if NS.isJoinCode(text) and NS.codeAnchor(node) then
            return text
        end
    end
    return nil
end
-- The panel is cloned into PlayerGui, but StarterGui keeps the template the
-- clones come from and some games write the code straight into it, so both
-- trees are searched and the screen in front of the player decides.
function presence.detectCode()
    if not settings.presence or not IS_MAS then
        return nil
    end
    local playerGui = presencePlayer:FindFirstChildOfClass("PlayerGui")
    local starterGui = game:GetService("StarterGui")
    for _, root in ipairs({ playerGui, starterGui }) do
        if root then
            local ok, code = pcall(function()
                return NS.scanJoinCode(root:GetDescendants())
            end)
            if ok and NS.isJoinCode(code) then
                return code
            end
        end
    end
    return nil
end
-- Make a Server! joins other servers through its own lobby: the player puts
-- the four character code in the game's code box and presses the game's Join
-- button. Roblox has no API for that, so the card's Join button fills the box
-- and presses Join, letting the game run its own teleport. That is also the
-- only way into a restricted server, which Roblox refuses to teleport to.
function NS.masJoinWithCode(code)
    code = NS.normalizeJoinCode(code)
    if not IS_MAS or not NS.isJoinCode(code) then
        return false, "no code"
    end
    local playerGui = presencePlayer:FindFirstChildOfClass("PlayerGui")
    if not playerGui then
        return false, "no PlayerGui"
    end
    local function ours(node)
        local current = node
        for _ = 1, 12 do
            if not current or current == game then
                return false
            end
            if current.ClassName == "ScreenGui" then
                local name = current.Name
                return name == "VaehzUI" or name == "MAS_LogicGraph" or name == "MAS_BuildInfo"
            end
            current = current.Parent
        end
        return false
    end
    local function contextOf(node)
        local parts = { string.lower(tostring(node.Name)) }
        local ownText = NS.guiText(node)
        if ownText then
            parts[#parts + 1] = string.lower(ownText)
        end
        local current = node.Parent
        for _ = 1, 4 do
            if not current or current.ClassName == "PlayerGui" then
                break
            end
            parts[#parts + 1] = string.lower(tostring(current.Name))
            local parentText = NS.guiText(current)
            if parentText then
                parts[#parts + 1] = string.lower(parentText)
            end
            current = current.Parent
        end
        return table.concat(parts, " ")
    end
    local ok, nodes = pcall(function()
        return playerGui:GetDescendants()
    end)
    if not ok or type(nodes) ~= "table" then
        return false, "no nodes"
    end
    local box, boxScore = nil, 0
    local button, buttonScore = nil, 0
    for _, node in ipairs(nodes) do
        local class = node.ClassName
        if (class == "TextBox" or class == "TextButton") and not ours(node) and NS.visibleInTree(node) then
            local name = string.lower(node.Name)
            local text = string.lower(tostring(NS.guiText(node) or ""))
            local ground = contextOf(node)
            if class == "TextBox" then
                local placeholder = ""
                local pOk, value = pcall(function()
                    return node.PlaceholderText
                end)
                if pOk and type(value) == "string" then
                    placeholder = string.lower(value)
                end
                local score = 0
                if string.find(placeholder, "code", 1, true) then score = score + 8 end
                if string.find(name, "code", 1, true) then score = score + 6 end
                if string.find(text, "code", 1, true) then score = score + 5 end
                if string.find(ground, "code", 1, true) then score = score + 4 end
                if string.find(ground, "join", 1, true) then score = score + 2 end
                if string.find(ground, "server", 1, true) then score = score + 1 end
                if score > boxScore then
                    box, boxScore = node, score
                end
            else
                local label = text ~= "" and text or name
                local score = 0
                if string.find(label, "join", 1, true) or string.find(name, "join", 1, true) then score = score + 10 end
                if string.find(label, "connect", 1, true) then score = score + 5 end
                if string.find(label, "enter", 1, true) or string.find(label, "submit", 1, true) then score = score + 3 end
                if string.find(label, "code", 1, true) then score = score + 3 end
                if string.find(ground, "code", 1, true) then score = score + 2 end
                if score > buttonScore then
                    button, buttonScore = node, score
                end
            end
        end
    end
    if not box or boxScore < 4 then
        return false, "no code box"
    end
    local setOk, setErr = pcall(function()
        box.Text = code
    end)
    if not setOk then
        return false, tostring(setErr)
    end
    if type(firesignal) == "function" then
        pcall(firesignal, box.FocusLost, true)
    end
    task.wait(0.1)
    if not button or buttonScore < 5 then
        return true, "typed"
    end
    -- Fire one signal only: firing both Activated and MouseButton1Click can
    -- run the same join callback twice.
    local chosen = button.Activated
    if type(getconnections) == "function" then
        local okAct, activated = pcall(getconnections, button.Activated)
        local hasActivated = okAct and type(activated) == "table" and #activated > 0
        if not hasActivated then
            local okClick, clicks = pcall(getconnections, button.MouseButton1Click)
            if okClick and type(clicks) == "table" and #clicks > 0 then
                chosen = button.MouseButton1Click
            end
        end
    end
    if type(firesignal) == "function" then
        pcall(firesignal, chosen)
        return true, "joined"
    end
    if not pcall(function()
        chosen:Fire()
    end) and chosen ~= button.Activated then
        pcall(function()
            button.Activated:Fire()
        end)
    end
    return true, "joined"
end
function presence.summary()
    if not settings.presence then
        return "Presence is off: nothing is sent and nothing is read."
    end
    if presence.status == "starting" or presence.status == "connecting" then
        return "Contacting the relay..."
    end
    if presence.status == "offline" then
        return "Relay unreachable (" .. tostring(presence.lastError) .. "). Retrying every " .. tostring(PRESENCE_POLL_EVERY) .. "s."
    end
    if presence.status == "limited" then
        local waitMinutes = math.max(1, math.floor((presence.cooldown - os.time()) / 60))
        return "Heartbeat paused for " .. tostring(waitMinutes) .. " min (relay daily limit); the list below keeps updating."
    end
    local list = presence.list()
    local inServer = 0
    for _, item in ipairs(list) do
        if item.inServer then
            inServer = inServer + 1
        end
    end
    if #list == 0 then
        return "Nobody found yet. A copy stays listed for " .. tostring(math.floor(PRESENCE_WINDOW / 60)) .. " min after its last heartbeat."
    end
    return tostring(#list) .. " using now: " .. tostring(inServer) .. " in this server, " .. tostring(#list - inServer) .. " elsewhere."
end
function NS.presenceNotify()
    if type(presence.onUpdate) == "function" then
        pcall(presence.onUpdate)
    end
end
--- Adopt a code: normalise it, save it and push the new heartbeat out now so
--- the other copies see it without waiting for the next 90 second tick.
function presence.setCode(value)
    local code = NS.normalizeJoinCode(value)
    if not NS.isJoinCode(code) then
        return false
    end
    if settings.joinCode ~= code or settings.joinCodeJob ~= (game.JobId or "") then
        settings.joinCode = code
        settings.joinCodeJob = game.JobId or ""
        NS.saveSettings("Server code")
        presence.nextPublish = 0
    end
    NS.presenceNotify()
    return true
end
--- The lobby panel is drawn a few seconds after the player lands and some
--- games only fill it in when the player opens it, so it is watched until it
--- shows a code; nothing has to be typed or pressed. A code that was saved for
--- this server is only kept while the panel agrees with it, so a stale value
--- cannot outlive the panel that is actually on screen.
function presence.ensureCode()
    if not settings.presence or not IS_MAS then
        return
    end
    local elapsed = 0
    local confirmed = 0
    while not unloaded and presence.running do
        local known = NS.joinCodeForThisServer()
        local code = presence.detectCode()
        if code then
            if code ~= known then
                -- The panel is the only source of truth: adopt whatever it
                -- shows, even over a value saved earlier for this job.
                presence.setCode(code)
            end
            confirmed = confirmed + 1
            if confirmed >= 2 then
                -- Two matching reads mean the panel has settled; stop walking
                -- PlayerGui so a large game is not scanned for the session.
                return
            end
        elseif known ~= "" then
            return
        end
        if elapsed >= 900 then
            -- Stop walking every GUI in the game after 15 minutes with no code.
            return
        end
        local step = elapsed < 60 and 6 or (elapsed < 300 and 30 or 120)
        task.wait(step)
        elapsed = elapsed + step
    end
end
function presence.stop()
    if presence.running then
        pcall(NS.presenceLeave)
    end
    presence.running = false
    presence.entries = {}
    presence.status = "off"
    NS.presenceNotify()
end
function presence.start()
    if presence.running then
        return
    end
    if not settings.presence then
        presence.stop()
        return
    end
    presence.running = true
    presence.status = "connecting"
    presence.left = false
    presence.nextPublish = 0
    presence.nextPoll = 0
    NS.presenceNotify()
    task.spawn(presence.ensureCode)
    task.spawn(function()
        while not unloaded and presence.running do
            local now = os.clock()
            if now >= presence.nextPoll then
                if NS.usersTabOpen and NS.usersTabOpen() then
                    pcall(NS.presencePoll)
                    pcall(NS.presenceNotify)
                    presence.nextPoll = now + PRESENCE_POLL_EVERY
                else
                    -- The relay request runs on the main thread, so a hidden
                    -- Users tab does not poll: check again on the next second.
                    presence.nextPoll = now + 1
                end
            end
            if now >= presence.nextPublish then
                pcall(NS.presencePublish)
                pcall(NS.presenceNotify)
                presence.nextPublish = now + (os.time() < presence.cooldown and 600 or PRESENCE_HEARTBEAT)
            end
            task.wait(1)
        end
    end)
end
-- ==========================================================================
-- Build focus helper. The server reports which part it resized last (firstPart
-- while the build shrinks, lastPart while it grows), and jumping the camera to
-- that part is the fastest way to see what is limiting the build size. The
-- request is armed here and stepped from RenderStepped so it never stalls the
-- build UI, and the camera type is handed back to the player afterwards.
-- ==========================================================================
local buildFocusTarget = nil
local buildFocusReadyAt = 0
local buildFocusTweening = false
function NS.requestBuildFocus(part)
    if typeof(part) == "Instance" and part:IsA("BasePart") then
        buildFocusTarget = part
        buildFocusReadyAt = 0
    end
end
function NS.stepBuildFocus()
    if not buildFocusTarget or buildFocusTweening then
        return
    end
    local now = os.clock()
    if now < buildFocusReadyAt then
        return
    end
    local target = buildFocusTarget
    buildFocusTarget = nil
    if not target.Parent then
        return
    end
    local camera = workspace.CurrentCamera
    if not camera then
        return
    end
    local distance = math.clamp(target.Size.Magnitude * 1.6 + 12, 14, 480)
    local goal = CFrame.lookAt(
        target.Position + Vector3.new(distance * 0.55, distance * 0.4, distance * 0.55),
        target.Position
    )
    local restoreCustom = camera.CameraType == Enum.CameraType.Custom
    local tween = TweenService:Create(camera, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
        CFrame = goal,
    })
    buildFocusTweening = true
    if restoreCustom then
        camera.CameraType = Enum.CameraType.Scriptable
    end
    local function finish()
        buildFocusTweening = false
        buildFocusReadyAt = os.clock() + 0.2
        local current = workspace.CurrentCamera
        if restoreCustom and current == camera and current.CameraType == Enum.CameraType.Scriptable then
            current.CameraType = Enum.CameraType.Custom
        end
    end
    tween:Play()
    tween.Completed:Once(finish)
    task.delay(1, finish)
end
track(game:GetService("RunService").RenderStepped:Connect(function()
    if unloaded or not buildFocusTarget then
        return
    end
    local ok, err = pcall(NS.stepBuildFocus)
    if not ok then
        buildFocusTarget = nil
        warn("MAS build focus: " .. tostring(err))
    end
end))
-- VLib tab icons are BuilderIcons font glyphs, but several names in that set
-- render blank on some clients. These tabs draw their icon from frames instead
-- (stats bars, model lines, paper, download arrow, check, pen, sliders, person)
-- and follow the tab colour through the label's TextColor3 signal.
function NS.paintTabIcon(label, builder)
    if not label then
        return
    end
    label.Text = ""
    label.TextScaled = false
    local parts = {}
    local canvas = Instance.new("Frame")
    canvas.Size = UDim2.fromScale(1, 1)
    canvas.BackgroundTransparency = 1
    canvas.ZIndex = 2
    canvas.Parent = label
    -- Tagged so a UI style swap can push the new accent into the shapes.
    canvas:SetAttribute("PaintedIcon", true)
    local color = label.TextColor3
    local function bar(sizeX, sizeY, offsetX, offsetY, rotation)
        local part = Instance.new("Frame")
        part.Size = UDim2.fromOffset(sizeX, sizeY)
        part.AnchorPoint = Vector2.new(0.5, 0.5)
        part.Position = UDim2.new(0.5, offsetX, 0.5, offsetY)
        part.Rotation = rotation or 0
        part.BackgroundColor3 = color
        part.BorderSizePixel = 0
        part.ZIndex = 2
        part.Parent = canvas
        parts[#parts + 1] = part
        return part
    end
    -- Circles reuse the same bar so they tint with the tab like the rest.
    local function disc(size, offsetX, offsetY)
        local part = bar(size, size, offsetX, offsetY)
        local round = Instance.new("UICorner")
        round.CornerRadius = UDim.new(1, 0)
        round.Parent = part
        return part
    end
    builder(bar, disc)
    label:GetPropertyChangedSignal("TextColor3"):Connect(function()
        for _, part in ipairs(parts) do
            part.BackgroundColor3 = label.TextColor3
        end
    end)
end
function NS.drawPaperIcon(label)
    NS.paintTabIcon(label, function(bar)
        bar(1, 15, -5, 0)
        bar(1, 15, 5, 0)
        bar(11, 1, 0, -7)
        bar(11, 1, 0, 7)
        bar(6, 1.2, 0, -3)
        bar(6, 1.2, 0, 0)
        bar(6, 1.2, 0, 3)
    end)
end
function NS.drawStatsIcon(label)
    NS.paintTabIcon(label, function(bar)
        bar(2.5, 6, -4.5, 3)
        bar(2.5, 10, 0, 1)
        bar(2.5, 13, 4.5, -0.5)
    end)
end
function NS.drawModelIcon(label)
    NS.paintTabIcon(label, function(bar)
        bar(9, 1.8, -3, -4.5)
        bar(9, 1.8, 0, 0)
        bar(9, 1.8, 3, 4.5)
    end)
end
-- Server rack: three stacked slots with a status dot, drawn rather than relying
-- on a glyph the BuilderIcons font may not carry for this name.
function NS.drawServerIcon(label)
    NS.paintTabIcon(label, function(bar)
        bar(11, 2.6, 0, -5)
        bar(11, 2.6, 0, 0)
        bar(11, 2.6, 0, 5)
        bar(2, 2, -3.5, -5)
        bar(2, 2, -3.5, 0)
        bar(2, 2, -3.5, 5)
    end)
end
-- Warning triangle with an exclamation mark: the Crashing tab.
function NS.drawCrashIcon(label)
    NS.paintTabIcon(label, function(bar)
        bar(1.8, 12, -4.3, 1, 22)
        bar(1.8, 12, 4.3, 1, -22)
        bar(11, 1.8, 0, 6)
        bar(1.8, 4.4, 0, -0.4)
        bar(1.8, 1.8, 0, 2.6)
    end)
end
function NS.drawDownloadIcon(label)
    NS.paintTabIcon(label, function(bar)
        bar(2, 9, 0, -2.5)
        bar(6.5, 2, -2.1, 1.3, -45)
        bar(6.5, 2, 2.1, 1.3, 45)
        bar(11, 1.6, 0, 6.5)
    end)
end
function NS.drawCheckIcon(label)
    NS.paintTabIcon(label, function(bar)
        bar(2, 5.2, -3.3, 0.5, 45)
        bar(2, 9.8, 1.1, -0.6, -45)
    end)
end
function NS.drawPenIcon(label)
    NS.paintTabIcon(label, function(bar)
        bar(2.8, 9, 0, 0, 45)
        -- Nib: a small square rotated 45 degrees, overlapping the body's end.
        bar(2.2, 2.2, 2.9, 2.9, 45)
    end)
end
function NS.drawSlidersIcon(label)
    NS.paintTabIcon(label, function(bar, disc)
        bar(12, 1.7, 0, -4.5)
        bar(12, 1.7, 0, 0)
        bar(12, 1.7, 0, 4.5)
        disc(3.4, -3.2, -4.5)
        disc(3.4, 2.8, 0)
        disc(3.4, -1.4, 4.5)
    end)
end
function NS.drawUserIcon(label)
    NS.paintTabIcon(label, function(bar, disc)
        disc(6.4, 0, -3.6)
        local shoulders = bar(12, 6, 0, 3.9)
        local round = Instance.new("UICorner")
        round.CornerRadius = UDim.new(1, 0)
        round.Parent = shoulders
    end)
end

-- Two people side by side: the Players tab.
function NS.drawPlayersIcon(label)
    NS.paintTabIcon(label, function(bar, disc)
        disc(5.2, -3.4, -3.6)
        local front = bar(9.5, 4.2, -3.4, 2.4)
        local r1 = Instance.new("UICorner")
        r1.CornerRadius = UDim.new(1, 0)
        r1.Parent = front
        disc(4.4, 3.4, -4.4)
        local back = bar(8, 3.6, 3.4, 1.4)
        local r2 = Instance.new("UICorner")
        r2.CornerRadius = UDim.new(1, 0)
        r2.Parent = back
    end)
end
-- A stylised "A" with a colour bar under it: the rich text tab.
function NS.drawTextIcon(label)
    NS.paintTabIcon(label, function(bar, disc)
        bar(1.7, 10, -4.2, -1)
        bar(1.7, 10, 4.2, -1)
        bar(10, 1.7, 0, -5.2)
        bar(8, 1.7, 0, 0.6)
        local underline = bar(12, 2.2, 0, 5.6)
        local round = Instance.new("UICorner")
        round.CornerRadius = UDim.new(0.5, 0)
        round.Parent = underline
    end)
end
-- ==========================================================================
local Window = VLib:CreateWindow({
    Title = "MAS Code Interpreter v" .. SCRIPT_VERSION,
    ToggleKey = Enum.KeyCode.RightShift,
    Accent = Color3.fromRGB(94, 115, 255),
})
MainWindow = Window
-- The editor needs horizontal room for a file rail, tabs and code. Keep the
-- window inside the viewport on small screens instead of hard-coding 532x410.
local viewport = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
function NS.clampSize(value, minimum, maximum)
    return math.max(minimum, math.min(maximum, value))
end
Window.SetSize(Window, Vector2.new(
    NS.clampSize(viewport.X - 80, 560, 1040),
    NS.clampSize(viewport.Y - 100, 440, 700)
))
-- The editor lays out from real pixel sizes, so re-measure after a resize.
local VisualsTab, StatsTab, UsersTab, UpdateTab, SettingsTab
-- Assigned at the bottom of the file; the Destroy GUI button needs it earlier.
local unloadInterpreter
local ModelTab, ScriptsTab, EditorTab, RichTextTab, ServerTab, CrashTab, PlayersTab
Window.OnSizeChanged(function(size)
    if EditorTab and EditorTab.refreshLayout then
        EditorTab.refreshLayout(size)
    end
end)
if IS_MAS then
    VisualsTab = Window:CreateTab({Name = "Main", Icon = "eye"})
    StatsTab = Window:CreateTab({Name = "Stats", Icon = "bar-chart-3"})
    ModelTab = Window:CreateTab({Name = "Model", Icon = "box"})
    ValidateTab = Window:CreateTab({Name = "Validate", Icon = "check"})
    ScriptsTab = Window:CreateTab({Name = "Scripts", Icon = "code"})
    EditorTab = Window:CreateTab({Name = "Editor", Icon = "pen-line"})
    RichTextTab = Window:CreateTab({Name = "Rich Text", Icon = "type"})
    SettingsTab = Window:CreateTab({Name = "Settings", Icon = "settings"})
    UsersTab = Window:CreateTab({Name = "Users", Icon = "users"})
    PlayersTab = Window:CreateTab({Name = "Players", Icon = "users"})
    ServerTab = Window:CreateTab({Name = "Server", Icon = "server"})
    CrashTab = Window:CreateTab({Name = "Crashing", Icon = "flame"})
    UpdateTab = Window:CreateTab({Name = "Update Log", Icon = "scroll-text"})
    -- The sub-tab API belongs to VLib; Main keeps its existing rows for now.
    NS.drawStatsIcon(StatsTab and StatsTab._icon)
    NS.drawModelIcon(ModelTab and ModelTab._icon)
    NS.drawPaperIcon(UpdateTab and UpdateTab._icon)
    NS.drawCheckIcon(ValidateTab and ValidateTab._icon)
    NS.drawPenIcon(EditorTab and EditorTab._icon)
    NS.drawTextIcon(RichTextTab and RichTextTab._icon)
    NS.drawSlidersIcon(SettingsTab and SettingsTab._icon)
    NS.drawUserIcon(UsersTab and UsersTab._icon)
    NS.drawPlayersIcon(PlayersTab and PlayersTab._icon)
    NS.drawServerIcon(ServerTab and ServerTab._icon)
    NS.drawCrashIcon(CrashTab and CrashTab._icon)
else
    -- Outside Make a Server! there is no build remote to import into, so the
    -- useful tabs are exporting the place, the script loaders and the editor.
    ModelTab = Window:CreateTab({Name = "Export", Icon = "box"})
    ScriptsTab = Window:CreateTab({Name = "Scripts", Icon = "code"})
    EditorTab = Window:CreateTab({Name = "Editor", Icon = "pen-line"})
    RichTextTab = Window:CreateTab({Name = "Rich Text", Icon = "type"})
    UsersTab = Window:CreateTab({Name = "Users"})
    PlayersTab = Window:CreateTab({Name = "Players", Icon = "users"})
    CrashTab = Window:CreateTab({Name = "Crashing", Icon = "flame"})
    UpdateTab = Window:CreateTab({Name = "Update Log", Icon = "scroll-text"})
    NS.drawDownloadIcon(ModelTab and ModelTab._icon)
    NS.drawPaperIcon(UpdateTab and UpdateTab._icon)
    NS.drawPenIcon(EditorTab and EditorTab._icon)
    NS.drawTextIcon(RichTextTab and RichTextTab._icon)
    NS.drawUserIcon(UsersTab and UsersTab._icon)
    NS.drawPlayersIcon(PlayersTab and PlayersTab._icon)
    NS.drawCrashIcon(CrashTab and CrashTab._icon)
end
-- Users has two sub-tabs: the live copies (as before) and every user the relay
-- history or the local history file has ever recorded.
NS.documentedUsersTabs = UsersTab:CreateSubTabs({
    { Name = "Live" },
    { Name = "All documented users" },
})
NS.documentedUsersTabs:Select("Live")
NS.documentedUsersLivePage = NS.documentedUsersTabs:Page()
-- The relay poll is a blocking request on the main thread. Only poll while
-- the Users tab is on screen so a closed tab never stalls a frame.
function NS.usersTabOpen()
    return UsersTab ~= nil and UsersTab._wrap ~= nil and UsersTab._wrap.Visible == true
end
-- The title bar carries two live bits: the update marker and the presence count.
-- One composer builds both, so one never overwrites the other.
local updateBadge = ""
function NS.refreshWindowTitle()
    if not Window._title or not Window._title.Parent then
        return
    end
    local title = "MAS Code Interpreter v" .. SCRIPT_VERSION
    if updateBadge ~= "" then
        title = title .. "  -  " .. updateBadge
    end
    local list = presence.list()
    if settings.presence and #list > 0 then
        title = title .. "  -  " .. tostring(#list) .. " using"
    end
    Window._title.Text = title
end
local statsRows = {}
-- Users tab: copies of this script that published a heartbeat recently. Each
-- user is shown as a large stat card with a Join button, built once and
-- rewritten in place so a poll does not rebuild the page.
local presenceCards = {}
local presenceSignature = ""
local presenceSummary = UsersTab:CreateLabel("Contacting the relay...")
-- The join code is a Make a Server! idea, so the rest of Roblox gets the list
-- only: no code is read off another game's screens or sent for one.
local presenceCode
if IS_MAS then
    presenceCode = UsersTab:CreateLabel("")
    local presenceCodeNote = UsersTab:CreateLabel(
        "The join code is read from the game's lobby panel by itself, so it cannot be set by hand to a code the panel is not showing.")
    presenceCodeNote.Instance.LayoutOrder = 5000
end
local presenceSortedNote = UsersTab:CreateLabel("Sorted: you first, then this server, then other servers.")
presenceSortedNote.Instance.LayoutOrder = 5001
local presenceShareNote = UsersTab:CreateLabel(IS_MAS
    and "Only display name, username, user id, place id, server id and join code are shared, through the public ntfy.sh relay. Settings -> Live presence turns it off."
    or "Only display name, username, user id, place id and server id are shared, through the public ntfy.sh relay. Settings -> Live presence turns it off.")
presenceShareNote.Instance.LayoutOrder = 5002
local presenceTeleport = game:GetService("TeleportService")
local presenceTween = game:GetService("TweenService")
local PRESENCE_CARD_HEIGHT = 236
local presenceFont = Font.new("rbxasset://fonts/families/Jura.json", Enum.FontWeight.Medium)
local presenceFontBold = Font.new("rbxasset://fonts/families/Jura.json", Enum.FontWeight.Bold)
local function presenceTheme()
    return (VLib and VLib.Theme) or {
        Background = Color3.fromRGB(16, 16, 16), Secondary = Color3.fromRGB(27, 27, 27),
        Element = Color3.fromRGB(34, 34, 34), ElementHover = Color3.fromRGB(42, 42, 42),
        Off = Color3.fromRGB(55, 55, 55), Stroke = Color3.fromRGB(171, 171, 171),
        Text = Color3.fromRGB(255, 255, 255), SubText = Color3.fromRGB(175, 175, 175),
        Accent = Color3.fromRGB(100, 160, 255),
    }
end
local function presencePart(class, props, parent)
    local inst = Instance.new(class)
    for key, value in pairs(props) do
        if key ~= "Parent" then
            inst[key] = value
        end
    end
    if parent then
        inst.Parent = parent
    end
    return inst
end
local function presenceHoverButton(button)
    button.MouseEnter:Connect(function()
        local t = presenceTheme()
        presenceTween:Create(button, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
            BackgroundColor3 = t.ElementHover or t.Element,
        }):Play()
    end)
    button.MouseLeave:Connect(function()
        local t = presenceTheme()
        local key = button:GetAttribute("ElementColor") or "Element"
        presenceTween:Create(button, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
            BackgroundColor3 = t[key] or t.Element,
        }):Play()
    end)
end
-- ==========================================================================
-- Documented users: every user the relay history or this machine has seen,
-- kept in a small JSON file so the count survives reloads.
-- ==========================================================================
NS.documentedUsers = NS.documentedUsers or {
    file = "MAS_Code_Interpreter_documented_users.json",
    users = {},
    loaded = false,
    dirty = false,
    fetching = false,
    raw = "",
    query = "",
    signature = "",
    status = "",
    rows = {},
    page = nil,
    countLabel = nil,
    summaryLabel = nil,
    statusLabel = nil,
    searchBox = nil,
}
function NS.documentedLoad()
    local d = NS.documentedUsers
    if d.loaded then
        return
    end
    d.loaded = true
    if type(isfile) ~= "function" or type(readfile) ~= "function" then
        return
    end
    local existsOk, exists = pcall(isfile, d.file)
    if not existsOk or not exists then
        return
    end
    local readOk, raw = pcall(readfile, d.file)
    if not readOk or type(raw) ~= "string" or raw == "" then
        return
    end
    local decodeOk, data = pcall(HttpService.JSONDecode, HttpService, raw)
    if not decodeOk or type(data) ~= "table" then
        return
    end
    local list = data.users or data
    if type(list) ~= "table" then
        return
    end
    for _, item in pairs(list) do
        if type(item) == "table" then
            local id = tonumber(item.u or item.user)
            if id then
                d.users[id] = {
                    u = id,
                    n = tostring(item.n or item.name or ("user " .. tostring(id))),
                    a = tostring(item.a or item.userName or ""),
                    p = tonumber(item.p or item.place) or 0,
                    g = tostring(item.g or item.placeName or ""),
                    j = tostring(item.j or item.job or ""),
                    v = tostring(item.v or item.version or ""),
                    first = tonumber(item.first) or tonumber(item.last) or 0,
                    last = tonumber(item.last) or tonumber(item.first) or 0,
                }
            end
        end
    end
end
function NS.documentedMerge(entry, stamp)
    local d = NS.documentedUsers
    NS.documentedLoad()
    if type(entry) ~= "table" then
        return false
    end
    local id = tonumber(entry.user or entry.u)
    if not id then
        return false
    end
    local prev = d.users[id]
    local function text(value, fallback)
        local textValue = value ~= nil and tostring(value) or ""
        if textValue ~= "" then
            return textValue
        end
        return tostring(fallback or "")
    end
    local time = tonumber(stamp) or tonumber(entry.time) or tonumber(entry.last) or os.time()
    local place = tonumber(entry.place or entry.p)
    if not place or place == 0 then
        place = prev and prev.p or 0
    end
    local rec = {
        u = id,
        n = text(entry.name or entry.n, prev and prev.n or ("user " .. tostring(id))),
        a = text(entry.userName or entry.a, prev and prev.a or ""),
        p = place,
        g = text(entry.placeName or entry.g, prev and prev.g or ""),
        j = text(entry.job or entry.j, prev and prev.j or ""),
        v = text(entry.version or entry.v, prev and prev.v or ""),
        first = prev and math.min(prev.first, time) or time,
        last = prev and math.max(prev.last, time) or time,
    }
    local changed = prev == nil
        or prev.n ~= rec.n or prev.a ~= rec.a or prev.p ~= rec.p
        or prev.g ~= rec.g or prev.j ~= rec.j or prev.v ~= rec.v
        or prev.last ~= rec.last or prev.first ~= rec.first
    d.users[id] = rec
    if changed then
        d.dirty = true
    end
    return changed
end
function NS.documentedSync()
    local d = NS.documentedUsers
    NS.documentedLoad()
    for _, entry in pairs(presence.entries) do
        NS.documentedMerge(entry, entry.time)
    end
end
function NS.documentedSave()
    local d = NS.documentedUsers
    if not d.dirty or type(writefile) ~= "function" then
        return
    end
    local list = {}
    for _, rec in pairs(d.users) do
        list[#list + 1] = rec
    end
    table.sort(list, function(a, b)
        return (a.last or 0) > (b.last or 0)
    end)
    local ok = pcall(writefile, d.file, HttpService:JSONEncode({ users = list }))
    if ok then
        d.dirty = false
    end
end
function NS.documentedFetch()
    local d = NS.documentedUsers
    if d.fetching then
        return
    end
    if not settings.presence then
        d.status = "Live presence is off: no history is read from the relay."
        if d.statusLabel then
            d.statusLabel.Text = d.status
        end
        return
    end
    d.fetching = true
    task.spawn(function()
        local ok, res = NS.presenceHttp({
            Url = PRESENCE_TOPIC .. "/json?poll=1&since=all",
            Method = "GET",
        })
        local newCount = 0
        if ok and type(res) == "table" and tonumber(res.StatusCode) == 200 then
            for line in tostring(res.Body or ""):gmatch("[^\r\n]+") do
                local lineOk, event = pcall(HttpService.JSONDecode, HttpService, line)
                if lineOk and type(event) == "table" and (event.event == nil or event.event == "message") then
                    local msgOk, data = pcall(HttpService.JSONDecode, HttpService, tostring(event.message or ""))
                    if msgOk and type(data) == "table" then
                        local id = tonumber(data.u)
                        -- Leave messages (x) carry no profile, so they must not create a user.
                        local leaving = data.x == true or data.x == 1 or data.x == "1"
                        if id and not leaving then
                            local stamp = tonumber(event.time) or tonumber(data.t) or os.time()
                            if NS.documentedMerge({
                                user = id,
                                name = data.n,
                                userName = data.a,
                                place = data.p,
                                placeName = data.g,
                                job = data.j,
                                version = data.v,
                            }, stamp) then
                                newCount = newCount + 1
                            end
                        end
                    end
                end
            end
            d.status = "Relay history read. New records: " .. tostring(newCount) .. "."
        else
            d.status = "Could not read the relay history right now."
        end
        d.fetching = false
        NS.documentedSave()
        NS.documentedRender()
    end)
end
function NS.documentedRow(parent, index)
    local d = NS.documentedUsers
    local theme = presenceTheme()
    local row = presencePart("Frame", {
        Name = "DocumentedUserRow" .. index, BackgroundColor3 = theme.Secondary, BorderSizePixel = 0,
        Size = UDim2.new(1, 0, 0, 54), LayoutOrder = 100 + index,
    }, parent)
    row:SetAttribute("ElementColor", "Secondary")
    row:SetAttribute("StrokeColor", "Stroke")
    presencePart("UICorner", { CornerRadius = UDim.new(0, 8) }, row)
    presencePart("UIStroke", { Color = theme.Stroke, Transparency = 0.65, Thickness = 1 }, row)
    local nameLabel = presencePart("TextLabel", {
        BackgroundTransparency = 1, Text = "-", FontFace = presenceFontBold,
        TextColor3 = theme.Text, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Center, TextTruncate = Enum.TextTruncate.AtEnd,
        Position = UDim2.new(0, 12, 0, 6), Size = UDim2.new(1, -170, 0, 20),
    }, row)
    nameLabel:SetAttribute("TextColor", "Text")
    local subLabel = presencePart("TextLabel", {
        BackgroundTransparency = 1, Text = "", FontFace = presenceFont,
        TextColor3 = theme.SubText, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Center, TextTruncate = Enum.TextTruncate.AtEnd,
        Position = UDim2.new(0, 12, 0, 28), Size = UDim2.new(1, -170, 0, 18),
    }, row)
    subLabel:SetAttribute("TextColor", "SubText")
    local badge = presencePart("TextLabel", {
        BackgroundTransparency = 1, Text = "", FontFace = presenceFontBold,
        TextColor3 = theme.Accent, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Right,
        TextYAlignment = Enum.TextYAlignment.Center, TextTruncate = Enum.TextTruncate.AtEnd,
        AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.new(0, 150, 0, 30),
    }, row)
    badge:SetAttribute("TextColor", "Accent")
    local api = { Instance = row, nameLabel = nameLabel, subLabel = subLabel, badge = badge }
    d.rows[index] = api
    return api
end
function NS.documentedRender()
    local d = NS.documentedUsers
    if not d.page then
        return
    end
    NS.documentedSync()
    NS.documentedSave()
    local all = {}
    for _, rec in pairs(d.users) do
        all[#all + 1] = rec
    end
    table.sort(all, function(a, b)
        if (a.last or 0) ~= (b.last or 0) then
            return (a.last or 0) > (b.last or 0)
        end
        return tostring(a.n or "") < tostring(b.n or "")
    end)
    local words = {}
    for word in string.gmatch(string.lower(d.raw or ""), "%S+") do
        words[#words + 1] = word
    end
    local list = {}
    for _, rec in ipairs(all) do
        local matched = true
        if #words > 0 then
            local hay = string.lower(table.concat({
                tostring(rec.n or ""), tostring(rec.a or ""), tostring(rec.u or ""),
                tostring(rec.p or ""), tostring(rec.g or ""), tostring(rec.j or ""), tostring(rec.v or ""),
            }, " "))
            for _, word in ipairs(words) do
                if not string.find(hay, word, 1, true) then
                    matched = false
                    break
                end
            end
        end
        if matched then
            list[#list + 1] = rec
        end
    end
    if d.countLabel then
        d.countLabel.Text = tostring(#all)
    end
    if d.summaryLabel then
        local summary
        if #words > 0 then
            summary = tostring(#list) .. " of " .. tostring(#all) .. " documented users match \"" .. tostring(d.raw or "") .. "\""
            if #list == 0 then
                summary = "No documented users match \"" .. tostring(d.raw or "") .. "\""
            end
        elseif #all == 0 then
            summary = "No documented users recorded yet. Press Refresh to read the relay history."
        else
            summary = "Every user the relay history or this machine has recorded, newest first."
        end
        d.summaryLabel.Text = summary
    end
    if d.statusLabel then
        d.statusLabel.Text = tostring(d.status or "")
    end
    local now = os.time()
    local signatureParts = { tostring(#list), tostring(#all), tostring(d.status or ""), d.raw or "" }
    for _, rec in ipairs(list) do
        local ageMinutes = math.floor(math.max(0, now - (tonumber(rec.last) or now)) / 60)
        signatureParts[#signatureParts + 1] = table.concat({
            tostring(rec.u), tostring(rec.n), tostring(rec.a), tostring(rec.p),
            tostring(rec.g), tostring(rec.v), tostring(rec.last), tostring(ageMinutes),
        }, "|")
    end
    local signature = table.concat(signatureParts, "\n")
    if signature == d.signature then
        return
    end
    d.signature = signature
    for index = 1, #list do
        local rec = list[index]
        local row = d.rows[index] or NS.documentedRow(d.page, index)
        row.Instance.Visible = true
        row.Instance.LayoutOrder = 100 + index
        row.nameLabel.Text = tostring(rec.n or ("user " .. tostring(rec.u)))
        local sub = tostring(rec.a or "") ~= "" and ("@" .. tostring(rec.a)) or "username unknown"
        sub = sub .. "  -  user ID " .. tostring(rec.u or "?")
        if tostring(rec.v or "") ~= "" then
            sub = sub .. "  -  v" .. tostring(rec.v)
        end
        local place = tostring(rec.g or "") ~= "" and tostring(rec.g)
            or (tonumber(rec.p or 0) > 0 and ("place " .. tostring(rec.p)) or "")
        if place ~= "" then
            sub = sub .. "  -  " .. place
        end
        row.subLabel.Text = sub
        local age = math.max(0, now - (tonumber(rec.last) or now))
        local ageText
        if age < 60 then
            ageText = tostring(age) .. "s ago"
        elseif age < 3600 then
            ageText = tostring(math.floor(age / 60)) .. "m ago"
        elseif age < 86400 then
            ageText = tostring(math.floor(age / 3600)) .. "h ago"
        else
            ageText = tostring(math.floor(age / 86400)) .. "d ago"
        end
        row.badge.Text = "last seen " .. ageText
    end
    for index = #list + 1, #d.rows do
        d.rows[index].Instance.Visible = false
    end
end
function NS.buildDocumentedUsersUI(page)
    local d = NS.documentedUsers
    d.page = page
    local theme = presenceTheme()
    local countCard = presencePart("Frame", {
        Name = "DocumentedCount", BackgroundColor3 = theme.Secondary, BorderSizePixel = 0,
        Size = UDim2.new(1, 0, 0, 86), LayoutOrder = 10,
    }, page)
    countCard:SetAttribute("ElementColor", "Secondary")
    countCard:SetAttribute("StrokeColor", "Stroke")
    presencePart("UICorner", { CornerRadius = UDim.new(0, 10) }, countCard)
    presencePart("UIStroke", { Color = theme.Stroke, Transparency = 0.55, Thickness = 1.5 }, countCard)
    local count = presencePart("TextLabel", {
        BackgroundTransparency = 1, Text = "0", FontFace = presenceFontBold,
        TextColor3 = theme.Accent, TextSize = 40, TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Center,
        Position = UDim2.new(0, 18, 0, 8), Size = UDim2.new(0, 220, 0, 70),
    }, countCard)
    count:SetAttribute("TextColor", "Accent")
    d.countLabel = count
    local caption = presencePart("TextLabel", {
        BackgroundTransparency = 1, Text = "documented users have used this script", FontFace = presenceFontBold,
        TextColor3 = theme.Text, TextSize = 16, TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Center, TextWrapped = true, TextTruncate = Enum.TextTruncate.AtEnd,
        Position = UDim2.new(0, 146, 0, 12), Size = UDim2.new(1, -164, 0, 40),
    }, countCard)
    caption:SetAttribute("TextColor", "Text")
    local captionSub = presencePart("TextLabel", {
        BackgroundTransparency = 1, Text = "Counted from the relay history and this machine's saved history.", FontFace = presenceFont,
        TextColor3 = theme.SubText, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Center, TextWrapped = true,
        Position = UDim2.new(0, 146, 0, 48), Size = UDim2.new(1, -164, 0, 28),
    }, countCard)
    captionSub:SetAttribute("TextColor", "SubText")
    local searchRow = presencePart("Frame", {
        Name = "DocumentedSearch", BackgroundColor3 = theme.Secondary, BorderSizePixel = 0,
        Size = UDim2.new(1, 0, 0, 40), LayoutOrder = 20,
    }, page)
    searchRow:SetAttribute("ElementColor", "Secondary")
    presencePart("UICorner", { CornerRadius = UDim.new(0, 8) }, searchRow)
    presencePart("UIStroke", { Color = theme.Stroke, Transparency = 0.7, Thickness = 1 }, searchRow)
    local box = presencePart("TextBox", {
        BackgroundColor3 = theme.Element, BorderSizePixel = 0, ClearTextOnFocus = false,
        FontFace = presenceFont, Text = "", PlaceholderText = "Search all users: name, @username, user id, place, version...",
        PlaceholderColor3 = theme.SubText, TextColor3 = theme.Text, TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Left,
        Position = UDim2.new(0, 8, 0, 5), Size = UDim2.new(1, -174, 0, 30),
    }, searchRow)
    box:SetAttribute("ElementColor", "Element")
    box:SetAttribute("TextColor", "Text")
    presencePart("UICorner", { CornerRadius = UDim.new(0, 6) }, box)
    presencePart("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, box)
    d.searchBox = box
    box:GetPropertyChangedSignal("Text"):Connect(function()
        local raw = box.Text or ""
        if raw == d.raw then
            return
        end
        d.raw = raw
        d.query = string.lower(raw)
        d.signature = ""
        NS.documentedRender()
    end)
    local refreshBtn = presencePart("TextButton", {
        Text = "", AutoButtonColor = false, BackgroundColor3 = theme.Element, BorderSizePixel = 0,
        AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -70, 0.5, 0), Size = UDim2.new(0, 78, 0, 30),
    }, searchRow)
    refreshBtn:SetAttribute("ElementColor", "Element")
    presencePart("UICorner", { CornerRadius = UDim.new(0, 6) }, refreshBtn)
    local refreshLabel = presencePart("TextLabel", {
        BackgroundTransparency = 1, Text = "Refresh", FontFace = presenceFontBold,
        TextColor3 = theme.Text, TextSize = 13, Size = UDim2.new(1, 0, 1, 0),
    }, refreshBtn)
    refreshLabel:SetAttribute("TextColor", "Text")
    presenceHoverButton(refreshBtn)
    refreshBtn.Activated:Connect(function()
        NS.documentedFetch()
    end)
    local clearBtn = presencePart("TextButton", {
        Text = "", AutoButtonColor = false, BackgroundColor3 = theme.Element, BorderSizePixel = 0,
        AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.new(0, 56, 0, 30),
    }, searchRow)
    clearBtn:SetAttribute("ElementColor", "Element")
    presencePart("UICorner", { CornerRadius = UDim.new(0, 6) }, clearBtn)
    local clearLabel = presencePart("TextLabel", {
        BackgroundTransparency = 1, Text = "Clear", FontFace = presenceFontBold,
        TextColor3 = theme.Text, TextSize = 13, Size = UDim2.new(1, 0, 1, 0),
    }, clearBtn)
    clearLabel:SetAttribute("TextColor", "Text")
    presenceHoverButton(clearBtn)
    clearBtn.Activated:Connect(function()
        box.Text = ""
    end)
    local summary = presencePart("TextLabel", {
        BackgroundTransparency = 1, Text = "", FontFace = presenceFontBold,
        TextColor3 = theme.Text, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left,
        TextWrapped = true, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
        LayoutOrder = 30,
    }, page)
    summary:SetAttribute("TextColor", "Text")
    d.summaryLabel = summary
    local status = presencePart("TextLabel", {
        BackgroundTransparency = 1, Text = "", FontFace = presenceFont,
        TextColor3 = theme.SubText, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left,
        TextWrapped = true, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
        LayoutOrder = 40,
    }, page)
    status:SetAttribute("TextColor", "SubText")
    d.statusLabel = status
end
do
    NS.documentedUsersTabs:Select("All documented users")
    local documentedPage = NS.documentedUsersTabs:Page()
    NS.documentedUsersTabs:Select("Live")
    NS.buildDocumentedUsersUI(documentedPage)
end
NS.documentedRender()
if settings.presence then
    NS.documentedFetch()
end
local presenceSearchRaw = ""
local presenceSearchQuery = ""
local presenceSearchTheme = presenceTheme()
local presenceSearchRow = presencePart("Frame", {
    Name = "PresenceSearch", BackgroundColor3 = presenceSearchTheme.Secondary, BorderSizePixel = 0,
    Size = UDim2.new(1, 0, 0, 40), LayoutOrder = 50,
}, NS.documentedUsersLivePage)
presenceSearchRow:SetAttribute("ElementColor", "Secondary")
presenceSearchRow:SetAttribute("StrokeColor", "Stroke")
presencePart("UICorner", { CornerRadius = UDim.new(0, 8) }, presenceSearchRow)
presencePart("UIStroke", { Color = presenceSearchTheme.Stroke, Transparency = 0.7, Thickness = 1 }, presenceSearchRow)
local presenceSearchBox = presencePart("TextBox", {
    BackgroundColor3 = presenceSearchTheme.Element, BorderSizePixel = 0, ClearTextOnFocus = false,
    FontFace = presenceFont, Text = "", PlaceholderText = "Search users: name, @username, place id, join code...",
    PlaceholderColor3 = presenceSearchTheme.SubText, TextColor3 = presenceSearchTheme.Text, TextSize = 13,
    TextXAlignment = Enum.TextXAlignment.Left,
    Position = UDim2.new(0, 8, 0, 5), Size = UDim2.new(1, -174, 0, 30),
}, presenceSearchRow)
presenceSearchBox:SetAttribute("ElementColor", "Element")
presenceSearchBox:SetAttribute("TextColor", "Text")
presencePart("UICorner", { CornerRadius = UDim.new(0, 6) }, presenceSearchBox)
presencePart("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, presenceSearchBox)
local presenceRefreshBtn = presencePart("TextButton", {
    Text = "", AutoButtonColor = false, BackgroundColor3 = presenceSearchTheme.Element, BorderSizePixel = 0,
    AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -76, 0.5, 0), Size = UDim2.new(0, 84, 0, 30),
}, presenceSearchRow)
presenceRefreshBtn:SetAttribute("ElementColor", "Element")
presencePart("UICorner", { CornerRadius = UDim.new(0, 6) }, presenceRefreshBtn)
local presenceRefreshLabel = presencePart("TextLabel", {
    BackgroundTransparency = 1, Text = "Refresh", FontFace = presenceFontBold,
    TextColor3 = presenceSearchTheme.Text, TextSize = 13, Size = UDim2.new(1, 0, 1, 0),
}, presenceRefreshBtn)
presenceRefreshLabel:SetAttribute("TextColor", "Text")
presenceHoverButton(presenceRefreshBtn)
local presenceClearBtn = presencePart("TextButton", {
    Text = "", AutoButtonColor = false, BackgroundColor3 = presenceSearchTheme.Element, BorderSizePixel = 0,
    AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.new(0, 62, 0, 30),
}, presenceSearchRow)
presenceClearBtn:SetAttribute("ElementColor", "Element")
presencePart("UICorner", { CornerRadius = UDim.new(0, 6) }, presenceClearBtn)
local presenceClearLabel = presencePart("TextLabel", {
    BackgroundTransparency = 1, Text = "Clear", FontFace = presenceFontBold,
    TextColor3 = presenceSearchTheme.Text, TextSize = 13, Size = UDim2.new(1, 0, 1, 0),
}, presenceClearBtn)
presenceClearLabel:SetAttribute("TextColor", "Text")
presenceHoverButton(presenceClearBtn)
presenceSearchBox:GetPropertyChangedSignal("Text"):Connect(function()
    local raw = presenceSearchBox.Text or ""
    if raw == presenceSearchRaw then
        return
    end
    presenceSearchRaw = raw
    presenceSearchQuery = string.lower(raw)
    presenceSignature = ""
    NS.presenceRender()
end)
presenceClearBtn.Activated:Connect(function()
    presenceSearchBox.Text = ""
end)
presenceRefreshBtn.Activated:Connect(function()
    task.spawn(function()
        if not settings.presence then
            NS.presenceNotify()
            return
        end
        if not presence.running then
            presence.start()
            return
        end
        NS.presencePoll()
        presence.nextPoll = os.clock() + PRESENCE_POLL_EVERY
        NS.presenceNotify()
    end)
end)
local function makePresenceCard()
    local theme = presenceTheme()
    local card = presencePart("Frame", {
        Name = "PresenceCard", BackgroundColor3 = theme.Element, BorderSizePixel = 0,
        Size = UDim2.new(1, 0, 0, PRESENCE_CARD_HEIGHT),
    }, NS.documentedUsersLivePage)
    card:SetAttribute("ElementColor", "Element")
    card:SetAttribute("StrokeColor", "Stroke")
    presencePart("UICorner", { CornerRadius = UDim.new(0, 10) }, card)
    presencePart("UIStroke", { Color = theme.Stroke, Transparency = 0.45, Thickness = 1.5 }, card)
    local display = presencePart("TextLabel", {
        BackgroundTransparency = 1, Text = "-", FontFace = presenceFontBold,
        TextColor3 = theme.Text, TextSize = 21, TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Center, TextTruncate = Enum.TextTruncate.AtEnd,
        Position = UDim2.new(0, 14, 0, 10), Size = UDim2.new(1, -180, 0, 28),
    }, card)
    display:SetAttribute("TextColor", "Text")
    local badge = presencePart("TextLabel", {
        BackgroundTransparency = 1, Text = "", FontFace = presenceFontBold,
        TextColor3 = theme.Accent, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Right,
        TextYAlignment = Enum.TextYAlignment.Center, TextTruncate = Enum.TextTruncate.AtEnd,
        AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 12), Size = UDim2.new(0, 150, 0, 22),
    }, card)
    badge:SetAttribute("TextColor", "Accent")
    local sub = presencePart("TextLabel", {
        BackgroundTransparency = 1, Text = "", FontFace = presenceFont,
        TextColor3 = theme.SubText, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Center, TextTruncate = Enum.TextTruncate.AtEnd,
        Position = UDim2.new(0, 14, 0, 40), Size = UDim2.new(1, -28, 0, 18),
    }, card)
    sub:SetAttribute("TextColor", "SubText")
    local function makeTile(caption, xScale, xOffset, y, valueSize)
        local tile = presencePart("Frame", {
            BackgroundColor3 = theme.Secondary, BorderSizePixel = 0,
            Position = UDim2.new(xScale, xOffset, 0, y), Size = UDim2.new(0.5, -18, 0, 48),
        }, card)
        tile:SetAttribute("ElementColor", "Secondary")
        presencePart("UICorner", { CornerRadius = UDim.new(0, 7) }, tile)
        local cap = presencePart("TextLabel", {
            BackgroundTransparency = 1, Text = caption, FontFace = presenceFont,
            TextColor3 = theme.SubText, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left,
            TextYAlignment = Enum.TextYAlignment.Center,
            Position = UDim2.new(0, 10, 0, 4), Size = UDim2.new(1, -20, 0, 13),
        }, tile)
        cap:SetAttribute("TextColor", "SubText")
        local val = presencePart("TextLabel", {
            BackgroundTransparency = 1, Text = "-", FontFace = presenceFontBold,
            TextColor3 = theme.Text, TextSize = valueSize or 17,
            TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Center,
            TextTruncate = Enum.TextTruncate.AtEnd,
            Position = UDim2.new(0, 10, 0, 19), Size = UDim2.new(1, -20, 0, 23),
        }, tile)
        val:SetAttribute("TextColor", "Text")
        return val
    end
    local placeId = makeTile("PLACE ID", 0, 14, 66, 18)
    local joinCode = makeTile("JOIN CODE", 0.5, 4, 66, 20)
    local placeName = makeTile("PLACE", 0, 14, 122, 15)
    local serverId = makeTile("SERVER ID", 0.5, 4, 122, 12)
    local btn = presencePart("TextButton", {
        Text = "", AutoButtonColor = false, BackgroundColor3 = theme.Off,
        BorderSizePixel = 0, Position = UDim2.new(0, 14, 0, 182),
        Size = UDim2.new(1, -148, 0, 42),
    }, card)
    btn:SetAttribute("ElementColor", "Off")
    presencePart("UICorner", { CornerRadius = UDim.new(0, 8) }, btn)
    local btnLabel = presencePart("TextLabel", {
        BackgroundTransparency = 1, Text = "", FontFace = presenceFontBold,
        TextColor3 = theme.Text, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Center,
        TextYAlignment = Enum.TextYAlignment.Center, TextTruncate = Enum.TextTruncate.AtEnd,
        Size = UDim2.new(1, -16, 1, 0), Position = UDim2.new(0, 8, 0, 0),
    }, btn)
    btnLabel:SetAttribute("TextColor", "Text")
    local copyBtn = presencePart("TextButton", {
        Text = "", AutoButtonColor = false, BackgroundColor3 = theme.Element, BorderSizePixel = 0,
        AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 182),
        Size = UDim2.new(0, 112, 0, 42),
    }, card)
    copyBtn:SetAttribute("ElementColor", "Element")
    presencePart("UICorner", { CornerRadius = UDim.new(0, 8) }, copyBtn)
    local copyLabel = presencePart("TextLabel", {
        BackgroundTransparency = 1, Text = "Copy info", FontFace = presenceFontBold,
        TextColor3 = theme.Text, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Center,
        TextYAlignment = Enum.TextYAlignment.Center, TextTruncate = Enum.TextTruncate.AtEnd,
        Size = UDim2.new(1, -8, 1, 0), Position = UDim2.new(0, 4, 0, 0),
    }, copyBtn)
    copyLabel:SetAttribute("TextColor", "Text")
    presenceHoverButton(copyBtn)
    local api = {
        Instance = card, name = display, badge = badge, sub = sub,
        placeId = placeId, joinCode = joinCode, placeName = placeName, serverId = serverId,
        joinBtn = btn, joinLabel = btnLabel, joinText = "", _canJoin = false, _onJoin = nil,
        copyBtn = copyBtn, copyLabel = copyLabel, _copyText = "",
    }
    btn.Activated:Connect(function()
        if type(api._onJoin) == "function" then
            local ok, err = pcall(api._onJoin)
            if not ok then
                warn("MAS join: " .. tostring(err))
            end
        end
    end)
    btn.MouseEnter:Connect(function()
        if api._canJoin then
            local t = presenceTheme()
            presenceTween:Create(btn, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
                BackgroundColor3 = t.Accent:Lerp(Color3.new(1, 1, 1), 0.16),
            }):Play()
        end
    end)
    btn.MouseLeave:Connect(function()
        local t = presenceTheme()
        presenceTween:Create(btn, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
            BackgroundColor3 = api._canJoin and t.Accent or (t.Off or t.Element),
        }):Play()
    end)
    copyBtn.Activated:Connect(function()
        if api._copyText == "" then
            return
        end
        local clip = nil
        if type(setclipboard) == "function" then
            clip = setclipboard
        elseif type(toclipboard) == "function" then
            clip = toclipboard
        end
        local copied = false
        if clip then
            local ok = pcall(clip, api._copyText)
            copied = ok
        end
        if copied then
            api.copyLabel.Text = "Copied!"
        else
            api.copyLabel.Text = "No clipboard"
            warn("MAS copy: " .. api._copyText)
        end
        task.delay(2, function()
            if api.Instance.Parent then
                api.copyLabel.Text = "Copy info"
            end
        end)
    end)
    return api
end
local function updatePresenceCard(card, item)
    local entry = item.entry
    local theme = presenceTheme()
    local where
    if item.self then
        where = "YOU  -  THIS SERVER"
    elseif item.inServer then
        where = "THIS SERVER"
    elseif entry.placeName ~= "" then
        where = entry.placeName
    else
        where = "PLACE " .. tostring(entry.place)
    end
    card.name.Text = tostring(entry.name)
    card.badge.Text = where
    local userName = tostring(entry.userName or "")
    local age = math.max(0, os.time() - entry.time)
    local ageText = age < 60 and (tostring(age) .. "s") or (tostring(math.floor(age / 60)) .. "m")
    local sub = userName ~= "" and ("@" .. userName) or "username unknown"
    sub = sub .. "  -  user ID " .. tostring(entry.user or "?")
    if tostring(entry.version or "") ~= "" then
        sub = sub .. "  -  v" .. tostring(entry.version)
    end
    sub = sub .. "  -  " .. ageText .. " ago"
    card.sub.Text = sub
    card.placeId.Text = tostring(entry.place or 0)
    card.joinCode.Text = item.joinCode ~= "" and item.joinCode or "-"
    card.placeName.Text = entry.placeName ~= "" and entry.placeName or "-"
    card.serverId.Text = entry.job ~= "" and entry.job or "-"
    local placeIdText = tostring(entry.place or 0)
    local placeLink = "https://www.roblox.com/games/" .. placeIdText
    local joinLink = placeLink
    if entry.job ~= "" then
        joinLink = "https://www.roblox.com/games/start?placeId=" .. placeIdText
            .. "&gameInstanceId=" .. tostring(entry.job)
    end
    card._copyText = table.concat({
        tostring(entry.name) .. (userName ~= "" and (" (@" .. userName .. ")") or ""),
        "User ID: " .. tostring(entry.user or "?"),
        "Place: " .. (entry.placeName ~= "" and entry.placeName or "-") .. " (" .. placeIdText .. ")",
        "Server ID: " .. (entry.job ~= "" and entry.job or "-"),
        "Join code: " .. (item.joinCode ~= "" and item.joinCode or "-"),
        "Place link: " .. placeLink,
        "Join link: " .. joinLink,
    }, "\n")
    local canJoin = not item.self and not item.inServer and (tonumber(entry.place) or 0) > 0
    card._canJoin = canJoin
    local label
    if item.self then
        label = "You are using this copy"
    elseif item.inServer then
        label = "Already in this server"
    elseif canJoin then
        label = "Join server  -  place " .. tostring(entry.place)
            .. (item.joinCode ~= "" and ("  -  " .. item.joinCode) or "")
    else
        label = "Join unavailable"
    end
    card.joinText = label
    card.joinLabel.Text = label
    if canJoin then
        card.joinBtn.BackgroundColor3 = theme.Accent
        card.joinBtn:SetAttribute("ElementColor", "Accent")
    else
        card.joinBtn.BackgroundColor3 = theme.Off or theme.Element
        card.joinBtn:SetAttribute("ElementColor", "Off")
    end
    if canJoin then
        card._onJoin = function()
            local function joinMessage(text, seconds)
                card.joinLabel.Text = text
                task.delay(seconds or 5, function()
                    if card.Instance.Parent and card.joinLabel.Text == text then
                        card.joinLabel.Text = card.joinText
                    end
                end)
            end
            if IS_MAS and item.joinCode ~= "" then
                local code = item.joinCode
                joinMessage("Joining with code " .. code .. "...", 5)
                local ok, action = pcall(NS.masJoinWithCode, code)
                if not ok then
                    warn("MAS join: " .. tostring(action))
                    action = nil
                end
                if action == "joined" then
                    return
                end
                if action == "typed" then
                    joinMessage("Code " .. code .. " typed  -  press the game's Join", 6)
                    return
                end
                local clip = nil
                if type(setclipboard) == "function" then
                    clip = setclipboard
                elseif type(toclipboard) == "function" then
                    clip = toclipboard
                end
                if clip and pcall(clip, code) then
                    joinMessage("Code " .. code .. " copied  -  paste it in the game's Join box", 6)
                else
                    joinMessage("Join with code " .. code .. " in the game's Join box", 6)
                end
                return
            end
            joinMessage("Joining " .. tostring(entry.name) .. "...", 5)
            local ok, err = pcall(function()
                if entry.job ~= "" then
                    presenceTeleport:TeleportToPlaceInstance(entry.place, entry.job, presencePlayer)
                else
                    presenceTeleport:Teleport(entry.place, presencePlayer)
                end
            end)
            if ok then
                task.delay(5, function()
                    if card.Instance.Parent and card.joinLabel.Text == "Joining " .. tostring(entry.name) .. "..." then
                        card.joinLabel.Text = card.joinText
                    end
                end)
            else
                local reason = string.lower(tostring(err))
                if string.find(reason, "restrict", 1, true)
                    or string.find(reason, "private", 1, true)
                    or string.find(reason, "permission", 1, true)
                    or string.find(reason, "not allowed", 1, true)
                    or string.find(reason, "not authorized", 1, true) then
                    card.joinLabel.Text = "Join restricted  -  use Copy info"
                else
                    card.joinLabel.Text = "Could not join  -  use Copy info"
                end
                warn("MAS join: " .. tostring(err))
                task.delay(3, function()
                    if card.Instance.Parent then
                        card.joinLabel.Text = card.joinText
                    end
                end)
            end
        end
    else
        card._onJoin = nil
    end
end
function NS.presenceRender()
    local all = presence.list()
    local list = {}
    local words = {}
    for word in string.gmatch(presenceSearchQuery, "%S+") do
        words[#words + 1] = word
    end
    for _, item in ipairs(all) do
        local matched = true
        if #words > 0 then
            local entry = item.entry
            local hay = string.lower(table.concat({
                tostring(entry.name or ""), tostring(entry.userName or ""), tostring(entry.user or ""),
                tostring(entry.place or ""), tostring(entry.placeName or ""), tostring(entry.job or ""),
                tostring(item.joinCode or ""), tostring(entry.version or ""),
            }, " "))
            for _, word in ipairs(words) do
                if not string.find(hay, word, 1, true) then
                    matched = false
                    break
                end
            end
        end
        if matched then
            list[#list + 1] = item
        end
    end
    local summary = presence.summary()
    if #words > 0 and settings.presence then
        summary = tostring(#list) .. " of " .. tostring(#all) .. " users match \"" .. presenceSearchRaw .. "\""
        if #list == 0 then
            summary = "No users match \"" .. presenceSearchRaw .. "\""
        end
    end
    local codeLine
    if not IS_MAS then
        codeLine = ""
    elseif not settings.presence then
        codeLine = "Server join code: off while presence is off."
    elseif NS.joinCodeForThisServer() ~= "" then
        codeLine = "Server join code: " .. NS.joinCodeForThisServer()
            .. "  -  people showing this code are in your server."
    else
        codeLine = "Server join code: not read yet  -  the lobby panel is read automatically as soon as it shows the code."
    end
    local signatureParts = { summary, codeLine }
    for _, item in ipairs(list) do
        local entry = item.entry
        signatureParts[#signatureParts + 1] = table.concat({
            tostring(entry.user), tostring(entry.name), tostring(entry.userName or ""),
            tostring(entry.place), tostring(entry.placeName), tostring(entry.job),
            tostring(item.joinCode), tostring(entry.version), tostring(entry.time),
            tostring(math.max(0, os.time() - entry.time)),
            tostring(item.self), tostring(item.inServer),
        }, "|")
    end
    local signature = table.concat(signatureParts, "\n")
    if signature == presenceSignature then
        return
    end
    presenceSignature = signature
    presenceSummary:Set(summary)
    if presenceCode then
        presenceCode:Set(codeLine)
    end
    local shown = math.min(#list, 20)
    for index = 1, shown do
        local card = presenceCards[index]
        if not card then
            card = makePresenceCard()
            presenceCards[index] = card
        end
        card.Instance.Visible = true
        card.Instance.LayoutOrder = 100 + index
        updatePresenceCard(card, list[index])
    end
    for index = shown + 1, #presenceCards do
        presenceCards[index].Instance.Visible = false
    end
    NS.documentedRender()
    NS.refreshWindowTitle()
end
presence.onUpdate = NS.presenceRender
NS.presenceRender()
function NS.isGeneratedVisual(inst)
    -- Plain prefix compares: this runs for every descendant and every
    -- ancestor, so pattern matching here adds up during streaming.
    local name = inst.Name
    if name == "MAS_VisualWires"
        or name == "LogicBlockGui"
        or name == "MAS_LogicGraph"
        or name == "MASFocusHighlight"
        or name == "MASFocusBox"
        or name == "MASFocusLabel"
        or name:sub(1, #"WireConnector_") == "WireConnector_"
        or name:sub(1, #"MAS_WireAttachment") == "MAS_WireAttachment" then
        return true
    end
    -- The only generated BaseParts are the port connectors (caught by name
    -- above) and the moving markers directly inside the wire folder. Skipping
    -- the ancestor walk for ordinary parts keeps a full workspace scan cheap.
    if inst:IsA("BasePart") then
        local parent = inst.Parent
        return parent ~= nil and parent.Name == "MAS_VisualWires"
    end
    local current = inst.Parent
    while current and current ~= workspace do
        local currentName = current.Name
        if currentName == "MAS_VisualWires"
            or currentName:sub(1, #"WireConnector_") == "WireConnector_"
            or currentName:sub(1, #"MAS_WireAttachment") == "MAS_WireAttachment" then
            return true
        end
        current = current.Parent
    end
    return false
end
function NS.findAllBasePartsRecursive(root)
    local target = root or workspace
    local ok, descendants = pcall(target.GetDescendants, target)
    if not ok then
        return {}
    end
    -- One native traversal instead of walking GetChildren recursively through
    -- Luau: on a large workspace this is several times faster.
    local parts = {}
    for _, inst in ipairs(descendants) do
        if inst:IsA("BasePart") and not NS.isGeneratedVisual(inst) then
            parts[#parts + 1] = inst
        end
    end
    return parts
end
local decodedInsertedCache = setmetatable({}, {__mode = "k"})
-- A refresh asks for the same child several times per block (data, label
-- signature, wire signature). FindFirstChild is a C++ tree lookup, so remember
-- the instance and revalidate its parent/name on each use.
local partInsertedCache = setmetatable({}, {__mode = "k"})
function NS.getInserted(part)
    local inserted = partInsertedCache[part]
    if inserted and inserted.Parent == part and inserted.Name == "Inserted" then
        return inserted
    end
    inserted = part:FindFirstChild("Inserted")
    partInsertedCache[part] = inserted
    return inserted
end
-- Bumped whenever an Inserted payload is decoded again. Visual and wire
-- signatures use this instead of embedding the full JSON string in every
-- cache key, which copies kilobytes per block on every refresh.
local dataVersion = 0
function NS.getData(part)
    if not part:IsA("BasePart") then
        return nil
    end
    -- Most parts in a build are not logic blocks. Once a part has no Inserted
    -- child, skip the FindFirstChild lookup until one is added.
    if NS.noInsertedParts[part] then
        return nil
    end
    local inserted = NS.getInserted(part)
    if not inserted or not inserted:IsA("StringValue") then
        if not inserted then
            NS.noInsertedParts[part] = true
        end
        return nil
    end
    -- A refresh touches every base part in the workspace, so decoding the same
    -- JSON over and over used to dominate the cost. The raw string is a cheap
    -- cache key: the game rewrites the whole value when a block changes.
    local raw = inserted.Value
    local cached = decodedInsertedCache[inserted]
    if cached and cached.raw == raw then
        if cached.ok then
            return cached.data
        end
        return nil
    end
    local ok, data = pcall(function()
        return HttpService:JSONDecode(raw)
    end)
    dataVersion += 1
    decodedInsertedCache[inserted] = {raw = raw, ok = ok, data = data, version = dataVersion}
    if ok then
        return data
    end
    return nil
end
-- Same order as the game's "Configure Logic Gate" popup.
local GATE_OPERATORS = { [0] = "==", [1] = "<=", [2] = ">=", [3] = "<", [4] = ">" }
-- Shared labels for the stats breakdown and the graph, keyed by opcode.
local OPCODE_NAMES = {
    [1] = "TouchEvent", [3] = "JoinEvent", [4] = "LeaveEvent", [5] = "DeathEvent",
    [6] = "SpawnEvent", [7] = "PromptEvent", [8] = "ChatEvent", [101] = "CommandExecutor",
    [102] = "Delayer", [103] = "Sequencer", [104] = "RateLimiter", [105] = "Randomizer",
    [108] = "LogicGate", [200] = "GUIBrick",
}
-- Short names keep the Compact and Badge variants readable at one-stud scale.
local LABEL_SHORT_NAMES = {
    [1] = "Touch", [3] = "Join", [4] = "Leave", [5] = "Death", [6] = "Spawn",
    [7] = "Prompt", [8] = "Chat", [101] = "Command", [102] = "Delay",
    [103] = "Sequence", [104] = "Rate", [105] = "Random", [108] = "Gate",
    [200] = "GUI",
}
function NS.labelKindName(opcode)
    return OPCODE_NAMES[opcode] or (opcode and ("Opcode " .. tostring(opcode)) or "Logic")
end
function NS.labelShortName(opcode)
    return LABEL_SHORT_NAMES[opcode] or NS.labelKindName(opcode)
end
local parseCache = setmetatable({}, {__mode = "k"})
function NS.parseUncached(data)
    if type(data) ~= "table" then
        return tostring(data)
    end
    local opcode = tonumber(data[1])
    if opcode == 1 then
        return "TouchEvent: source=" .. tostring(data[2] or 0) .. " target=" .. tostring(data[3] or 0)
    elseif opcode == 3 then
        return "JoinEvent: target=" .. tostring(data[2] or 0)
    elseif opcode == 4 then
        return "LeaveEvent: target=" .. tostring(data[2] or 0)
    elseif opcode == 5 then
        return "DeathEvent: target=" .. tostring(data[2] or 0)
    elseif opcode == 6 then
        return "SpawnEvent: target=" .. tostring(data[2] or 0)
    elseif opcode == 7 then
        return ("PromptEvent: promptClass=%s fire=%s act=%s obj=%s maxDist=%s hold=%s cooldown=%s key=%s")
            :format(tostring(data[2] or 0), tostring(data[3] or 0), tostring(data[4] or ""),
                tostring(data[5] or ""), tostring(data[6] or 0), tostring(data[7] or 0),
                tostring(data[8] or 0), tostring(data[9] or ""))
    elseif opcode == 8 then
        return "ChatEvent: target=" .. tostring(data[2] or 0)
    elseif opcode == 101 then
        return "CommandExecutor: '" .. tostring(data[2] or "") .. "'"
    elseif opcode == 102 then
        return "Delayer: delay=" .. tostring(data[2] or 1) .. "s target=" .. tostring(data[3] or 0)
    elseif opcode == 103 then
        local steps = {}
        if type(data[2]) == "table" then
            for index, step in ipairs(data[2]) do
                if type(step) == "table" then
                    steps[#steps + 1] = tostring(step[1] or "0") .. "s->" .. tostring(step[2] or 0)
                else
                    steps[#steps + 1] = tostring(step)
                end
            end
        end
        return "Sequencer: count=" .. tostring(data[3] or #steps) .. " [" .. table.concat(steps, ", ") .. "]"
    elseif opcode == 104 then
        return ("RateLimiter: signalTo=%s maxUses=%s window=%ss")
            :format(tostring(data[2] or 0), tostring(data[3] or 1), tostring(data[4] or 1))
    elseif opcode == 105 then
        return "Randomizer: true->" .. tostring(data[2] or 0) .. " false->" .. tostring(data[3] or 0) .. " chance=" .. tostring(data[4] or 50) .. "%"
    elseif opcode == 200 then
        local buttons = type(data[3]) == "table" and data[3] or {}
        local names = {}
        for _, button in ipairs(buttons) do
            if type(button) == "table" then
                local label = tostring(button.t or "Button"):gsub("[\r\n]+", " ")
                names[#names + 1] = label .. (button.sI ~= nil and (" → " .. tostring(button.sI)) or "")
            end
        end
        return "GUIBrick: " .. (#names > 0 and table.concat(names, "  |  ") or "no buttons")
    elseif opcode == 108 then
        local mode = tonumber(data[5]) or 0
        local operator = GATE_OPERATORS[mode] or "?"
        return ("LogicGate: %s %s %s true->%s false->%s")
            :format(tostring(data[2] or "var"), operator, tostring(data[3] or "val"),
                tostring(data[6] or 0), tostring(data[7] or 0))
    end
    return "Opcode " .. tostring(data[1])
end
-- The decoded payload is immutable, and the graph asks for the same label
-- several times per node (title, search text, detail).
local function parse(data)
    if type(data) ~= "table" then
        return tostring(data)
    end
    local cached = parseCache[data]
    if cached then
        return cached
    end
    local result = NS.parseUncached(data)
    parseCache[data] = result
    return result
end
function NS.escapeRichText(text)
    return tostring(text):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"):gsub('"', "&quot;")
end
function NS.highlightGraphText(text)
    local pieces = {}
    local cursor = 1
    local operators = {">=", "<=", "==", "~=", "->", "→", "•", "=", ":", ";", "+", "-", "*", "/", "%", "[", "]", "(", ")"}
    local function addColored(value, color)
        pieces[#pieces + 1] = '<font color="' .. color .. '">' .. NS.escapeRichText(value) .. "</font>"
    end
    while cursor <= #text do
        local remainder = text:sub(cursor)
        local whitespace = remainder:match("^(%s+)")
        if whitespace then
            pieces[#pieces + 1] = NS.escapeRichText(whitespace)
            cursor = cursor + #whitespace
        else
            local character = text:sub(cursor, cursor)
            if character == '"' or character == "'" then
                local quote = character
                local endCursor = cursor + 1
                while endCursor <= #text do
                    local current = text:sub(endCursor, endCursor)
                    if current == "\\" then
                        endCursor = math.min(endCursor + 2, #text + 1)
                    elseif current == quote then
                        endCursor = endCursor + 1
                        break
                    else
                        endCursor = endCursor + 1
                    end
                end
                addColored(text:sub(cursor, endCursor - 1), "#A5E075")
                cursor = endCursor
            else
                local word = remainder:match("^([%a_][%w_]*)")
                local number = remainder:match("^%-?%d+%.?%d*[eE][%+%-]?%d+%%?")
                    or remainder:match("^%-?%d+%.?%d*%%?")
                if word then
                    local following = text:sub(cursor + #word):match("^%s*(.)")
                    if word == "true" or word == "false" then
                        addColored(word, "#C3E88D")
                    elseif following == "=" or text:sub(cursor + #word):match("^%s*%-%>") then
                        addColored(word, "#68DDF5")
                    else
                        pieces[#pieces + 1] = NS.escapeRichText(word)
                    end
                    cursor = cursor + #word
                elseif number then
                    addColored(number, "#C792EA")
                    cursor = cursor + #number
                else
                    local matchedOperator
                    for _, operator in ipairs(operators) do
                        if text:sub(cursor, cursor + #operator - 1) == operator then
                            matchedOperator = operator
                            break
                        end
                    end
                    if matchedOperator then
                        addColored(matchedOperator, "#FF79C6")
                        cursor = cursor + #matchedOperator
                    else
                        pieces[#pieces + 1] = NS.escapeRichText(character)
                        cursor = cursor + 1
                    end
                end
            end
        end
    end
    return table.concat(pieces)
end
-- Renders one dropdown row: keys in steel blue, values highlighted like code.
function NS.highlightDetailLine(text)
    text = tostring(text)
    local stepLabel, stepRest = text:match("^(Step%s+%d+)(.*)$")
    if stepLabel then
        return '<font color="#68DDF5">' .. NS.escapeRichText(stepLabel) .. "</font>"
            .. NS.highlightGraphText(stepRest)
    end
    local key, value = text:match("^(.-):%s*(.*)$")
    if key then
        return '<font color="#8FB8D8">' .. NS.escapeRichText(key) .. "</font>"
            .. '<font color="#5D6B82">:</font> ' .. NS.highlightGraphText(value)
    end
    return NS.highlightGraphText(text)
end
-- Word-wraps code lines by hand so the second and later lines of a command
-- sit under the first (hanging indent) instead of snapped back to the margin.
function NS.wrapIndented(commandText, width)
    local lines = {}
    for logicalLine in (commandText .. "\n"):gmatch("(.-)\n") do
        logicalLine = logicalLine:gsub("^%s+", ""):gsub("%s+$", "")
        if logicalLine == "" then
            lines[#lines + 1] = ""
        else
            local first = true
            local current = ""
            for word in logicalLine:gmatch("%S+") do
                local candidate
                if current == "" then
                    candidate = word
                else
                    candidate = current .. " " .. word
                end
                local limit = first and width or (width - 2)
                if #candidate > limit and current ~= "" then
                    lines[#lines + 1] = (first and "" or "  ") .. current
                    first = false
                    current = word
                else
                    current = candidate
                end
            end
            lines[#lines + 1] = (first and "" or "  ") .. current
        end
    end
    return lines
end
local graphDetailCache = setmetatable({}, {__mode = "k"})
function NS.buildGraphDetail(data)
    if type(data) == "table" and tonumber(data[1]) == 108 then
        -- Gates read like a small black-box block: the comparison, then the
        -- two indented branches.
        local operator = GATE_OPERATORS[tonumber(data[5]) or 0] or "?"
        local text = ("%s %s %s\n  true->%s\n  false->%s"):format(
            tostring(data[2] or "var"), operator, tostring(data[3] or "val"),
            tostring(data[6] or 0), tostring(data[7] or 0))
        return NS.highlightGraphText(text)
    end
    if type(data) ~= "table" or tonumber(data[1]) ~= 101 or type(data[2]) ~= "string" then
        local detail = parse(data):gsub("^[^:]+:%s*", "", 1)
        return NS.highlightGraphText(detail)
    end
    -- A lone "/" separates commands inside these blocks, so turn it into a
    -- line break instead of letting long payloads run together. Long commands
    -- wrap here first, so every continuation line is indented by two spaces.
    local text = (data[2]:gsub("%s*/%s*", "\n"))
    local wrapped = NS.wrapIndented(text, 34)
    local colored = {}
    for _, line in ipairs(wrapped) do
        colored[#colored + 1] = NS.highlightGraphText(line)
    end
    return table.concat(colored, "\n"), #wrapped
end
function NS.formatGraphDetail(data)
    if type(data) ~= "table" then
        return NS.buildGraphDetail(data)
    end
    local cached = graphDetailCache[data]
    if cached then
        return cached.text, cached.lines
    end
    local text, lines = NS.buildGraphDetail(data)
    graphDetailCache[data] = {text = text, lines = lines}
    return text, lines
end
local function graphLuauQuote(value)
    local text = tostring(value == nil and "" or value)
    text = text:gsub("\\", "\\\\")
    text = text:gsub('"', '\\"')
    text = text:gsub("\n", "\\n")
    text = text:gsub("\r", "\\r")
    text = text:gsub("\t", "\\t")
    return '"' .. text .. '"'
end
-- Graph -> Luau: turns every graph node and its signal ids into one standalone
-- script. Each block becomes a handler on its ClassId ids and calls emit() for
-- its output signals, so the generated script keeps the same signal flow.
function NS.graphToLuau(nodes)
    local lines = {}
    local function add(line)
        lines[#lines + 1] = line
    end
    local function quote(value)
        return graphLuauQuote(value)
    end
    local function signal(id)
        return quote(NS.signalKey(id))
    end
    local function emitCall(id, args)
        local head = "emit(" .. signal(id)
        if args ~= nil and args ~= "" then
            return head .. ", " .. args .. ")"
        end
        return head .. ")"
    end
    local function joinIds(ids)
        local parts = {}
        for _, id in ipairs(ids or {}) do
            parts[#parts + 1] = tostring(id)
        end
        if #parts == 0 then
            return "none"
        end
        return table.concat(parts, ", ")
    end
    local function addEmit(target, indent, args)
        if target == nil or tostring(target) == "" then
            add(indent .. "-- no output signal")
            return
        end
        add(indent .. emitCall(target, args))
    end
    local nodeList = type(nodes) == "table" and nodes or {}
    add("-- MAS logic graph -> Luau")
    add("-- Generated by MAS Code Interpreter (Logic graph > Luau).")
    add(("-- %d block(s). Signals keep their block ids: emit(id, ...) fires one."):format(#nodeList))
    add("-- Stop it from another script with getgenv().MAS_StopClientReading(), or keep")
    add("-- the function this chunk returns. Stopping disconnects every listener.")
    add([==[local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local localPlayer = Players.LocalPlayer
local listeners = {}
local connections = {}
local stopped = false
local function track(connection)
    connections[#connections + 1] = connection
    return connection
end
local function on(id, fn)
    if stopped then
        return
    end
    id = tostring(id)
    local list = listeners[id]
    if not list then
        list = {}
        listeners[id] = list
    end
    list[#list + 1] = fn
end
local function emit(id, ...)
    if stopped then
        return
    end
    id = tostring(id)
    for _, fn in ipairs(listeners[id] or {}) do
        local ok, err = pcall(fn, ...)
        if not ok then
            warn("[graph] listener for " .. id .. ": " .. tostring(err))
        end
    end
    if stopped then
        return
    end
    local gui = localPlayer and localPlayer:FindFirstChild("PlayerGui")
    if not gui or type(getconnections) ~= "function" then
        return
    end
    for _, object in ipairs(gui:GetDescendants()) do
        local raw = object:GetAttribute("SignalId")
        if raw ~= nil and tostring(raw) == id then
            for _, name in ipairs({"onClick", "onInputBegan", "onInputEnded"}) do
                local ok, hooked = pcall(getconnections, object[name])
                if ok and type(hooked) == "table" then
                    for _, connection in ipairs(hooked) do
                        pcall(function()
                            if type(connection) == "function" then
                                connection()
                            elseif type(connection) == "table" then
                                if type(connection.Fire) == "function" then
                                    connection:Fire()
                                elseif type(connection.func) == "function" then
                                    connection.func()
                                end
                            end
                        end)
                    end
                end
            end
        end
    end
end
local function sendCommand(command)
    local client = ReplicatedStorage:FindFirstChild("HDAdminClient")
    local signals = client and client:FindFirstChild("Signals")
    local remote = signals and signals:FindFirstChild("RequestCommand")
    if not remote then
        warn("[graph] HD Admin RequestCommand is not available")
        return
    end
    local rankRemote = signals:FindFirstChild("RetrieveServerRanks")
    local me = Players.LocalPlayer
    local ranked = false
    if rankRemote and me then
        local okRank, ranks = pcall(function()
            return rankRemote:InvokeServer()
        end)
        if okRank and type(ranks) == "table" then
            for _, entry in ipairs(ranks) do
                local player = entry.Player
                if player == me or tostring(player) == me.Name then
                    local rankId = tonumber(entry.RankId)
                    ranked = rankId ~= nil and rankId > 0
                    break
                end
            end
        end
    end
    if not ranked then
        warn("[graph] command skipped: you do not have a rank on this server")
        return
    end
    command = tostring(command or "")
    local first = command:sub(1, 1)
    if first ~= ";" and first ~= "!" and first ~= ":" then
        command = ";" .. command
    end
    local ok, err = pcall(function()
        remote:InvokeServer(command)
    end)
    if not ok then
        warn("[graph] command failed: " .. tostring(err))
    end
end
local variables = {}
local function getVar(name)
    return variables[name]
end
local function setVar(name, value)
    variables[name] = value
end
local function sameValue(a, b)
    local numberA, numberB = tonumber(a), tonumber(b)
    if numberA and numberB then
        return numberA == numberB
    end
    return tostring(a) == tostring(b)
end
local function onJoin(fn)
    track(Players.PlayerAdded:Connect(fn))
end
local function onLeave(fn)
    track(Players.PlayerRemoving:Connect(fn))
end
local function onSpawn(fn)
    local function hook(player)
        track(player.CharacterAdded:Connect(function(character)
            fn(player, character)
        end))
    end
    track(Players.PlayerAdded:Connect(hook))
    for _, player in ipairs(Players:GetPlayers()) do
        hook(player)
    end
end
local function onDeath(fn)
    local function hookCharacter(player, character)
        if not character or not character.Parent then
            return
        end
        local humanoid = character:FindFirstChildOfClass("Humanoid")
        if not humanoid then
            local ok, found = pcall(function()
                return character:WaitForChild("Humanoid", 5)
            end)
            if ok and found then
                humanoid = found
            end
        end
        if not humanoid then
            return
        end
        track(humanoid.Died:Connect(function()
            fn(player)
        end))
    end
    local function hook(player)
        track(player.CharacterAdded:Connect(function(character)
            hookCharacter(player, character)
        end))
        if player.Character then
            hookCharacter(player, player.Character)
        end
    end
    track(Players.PlayerAdded:Connect(hook))
    for _, player in ipairs(Players:GetPlayers()) do
        hook(player)
    end
end
local function onChat(fn)
    local function hook(player)
        track(player.Chatted:Connect(function(message)
            fn(player, message)
        end))
    end
    track(Players.PlayerAdded:Connect(hook))
    for _, player in ipairs(Players:GetPlayers()) do
        hook(player)
    end
end
local function blockHasId(object, wanted)
    local raw = object:GetAttribute("ClassId")
    if raw == nil then
        return false
    end
    local ok, decoded = pcall(function()
        return HttpService:JSONDecode(raw)
    end)
    if not ok then
        decoded = raw
    end
    if type(decoded) == "table" then
        for _, id in pairs(decoded) do
            if tostring(id) == wanted then
                return true
            end
        end
        return false
    end
    return tostring(decoded) == wanted
end
local function findBlocks(classId)
    local wanted = tostring(classId)
    local found = {}
    for _, object in ipairs(workspace:GetDescendants()) do
        if object:IsA("BasePart") and blockHasId(object, wanted) then
            found[#found + 1] = object
        end
    end
    return found
end
local rateWindows = {}
local function canRun(key, maxUses, window)
    local now = os.clock()
    local state = rateWindows[key]
    if not state or now - state.start >= window then
        state = {start = now, uses = 0}
        rateWindows[key] = state
    end
    if state.uses >= maxUses then
        return false
    end
    state.uses = state.uses + 1
    return true
end
local function onTouch(classId, fn)
    local function bind(part)
        track(part.Touched:Connect(function(hit)
            local parent = hit and hit.Parent
            if not parent then
                return
            end
            local player = Players:GetPlayerFromCharacter(parent)
            if player then
                fn(player, hit)
            end
        end))
    end
    local function bindAll()
        local parts = findBlocks(classId)
        for _, part in ipairs(parts) do
            bind(part)
        end
        return #parts > 0
    end
    if bindAll() then
        return
    end
    task.spawn(function()
        local waited = 0
        while not stopped and waited < 15 do
            task.wait(0.5)
            waited = waited + 0.5
            if bindAll() then
                return
            end
        end
        if not stopped then
            warn("[graph] no block with ClassId " .. tostring(classId))
        end
    end)
end
local function onPrompt(classId, fn)
    local wanted = tostring(classId)
    local function bindAll()
        local bound = 0
        for _, object in ipairs(workspace:GetDescendants()) do
            if object:IsA("ProximityPrompt") then
                if blockHasId(object, wanted) or (object.Parent and blockHasId(object.Parent, wanted)) then
                    track(object.Triggered:Connect(function(player)
                        fn(player)
                    end))
                    bound = bound + 1
                end
            end
        end
        return bound > 0
    end
    if bindAll() then
        return
    end
    task.spawn(function()
        local waited = 0
        while not stopped and waited < 15 do
            task.wait(0.5)
            waited = waited + 0.5
            if bindAll() then
                return
            end
        end
        if not stopped then
            warn("[graph] no prompt with ClassId " .. wanted)
        end
    end)
end
local function stop()
    if stopped then
        return
    end
    stopped = true
    for _, connection in ipairs(connections) do
        pcall(function()
            connection:Disconnect()
        end)
    end
    table.clear(connections)
    table.clear(listeners)
    table.clear(rateWindows)
    table.clear(variables)
end]==])
    -- Register stop before any binding runs: a binding can yield (onDeath waits
    -- for a Humanoid), and the stop function must exist even then. The
    -- interpreter's MAS_StopClientReading is kept when it is present so it
    -- still returns the count and reads the stops table fresh.
    add("")
    add("-- Stop from another script: getgenv().MAS_StopClientReading() stops every")
    add("-- generated graph script started this session. The returned function")
    add("-- stops only this one.")
    add("if type(getgenv) == \"function\" then")
    add("    local stops = getgenv().MAS_LogicGraphStops")
    add("    if type(stops) ~= \"table\" then")
    add("        stops = {}")
    add("        getgenv().MAS_LogicGraphStops = stops")
    add("    end")
    add("    stops[#stops + 1] = stop")
    add("    if type(getgenv().MAS_StopClientReading) ~= \"function\" then")
    add("        getgenv().MAS_StopClientReading = function()")
    add("            local list = getgenv().MAS_LogicGraphStops")
    add("            local count = 0")
    add("            if type(list) == \"table\" then")
    add("                for index = #list, 1, -1 do")
    add("                    local fn = list[index]")
    add("                    if type(fn) == \"function\" then")
    add("                        pcall(fn)")
    add("                        count = count + 1")
    add("                    end")
    add("                end")
    add("                table.clear(list)")
    add("            end")
    add("            return count")
    add("        end")
    add("    end")
    add("end")
    -- True only for one simple quoted literal ("text" or 'text'), not for an
    -- expression such as "a" .. "b" that happens to end in a quote.
    local function quotedLiteral(text)
        local first = text:sub(1, 1)
        if (first ~= '"' and first ~= "'") or #text < 2 or text:sub(-1) ~= first then
            return false
        end
        local escaped = false
        for index = 2, #text - 1 do
            local char = text:sub(index, index)
            if escaped then
                escaped = false
            elseif char == "\\" then
                escaped = true
            elseif char == first then
                return false
            end
        end
        return not escaped
    end
    local function valueExpression(raw)
        local text = tostring(raw == nil and "" or raw):match("^%s*(.-)%s*$")
        local inner = text:match("^%$%{(.-)%}$")
        if inner then
            local word, rest = inner:match("^%s*;?%s*(%S+)%s*(.-)%s*$")
            word = (word or ""):lower()
            if word == "getvariable" or word == "getvar" then
                local name = rest:match("^(%S+)")
                if name then
                    return "getVar(" .. quote(name) .. ")"
                end
                return nil
            elseif word == "getstat" then
                local _, stat = rest:match("^(%S+)%s+(%S+)")
                if stat then
                    return "getVar(" .. quote(stat) .. ")"
                end
                return nil
            end
            return nil
        end
        if text == "" then
            return '""'
        end
        if tonumber(text) ~= nil or text == "true" or text == "false" then
            return text
        end
        if quotedLiteral(text) then
            return text
        end
        return quote(text)
    end
    -- A slash separates commands only when it has a space next to it, sits at
    -- an end, or starts the next ";command". "http://", "a/b" paths and "1/2"
    -- stay in one piece.
    local function splitCommands(text)
        local pieces = {}
        local start = 1
        local index = 1
        local length = #text
        -- Positions that must never act as a command separator: anything
        -- inside a tag, the rich-text content between an opening and its
        -- closing tag, and anything inside a quoted string. Rich text in a
        -- CommandExecutor command (e.g. `;chat <font color="red">a / b</font>`)
        -- must stay in one piece instead of being split into separate calls.
        local protected = {}
        do
            local depth = 0
            local inSingle = false
            local inDouble = false
            local i = 1
            while i <= length do
                local c = text:sub(i, i)
                if inSingle then
                    protected[i] = true
                    if c == "'" then
                        inSingle = false
                    end
                    i = i + 1
                elseif inDouble then
                    protected[i] = true
                    if c == '"' then
                        inDouble = false
                    end
                    i = i + 1
                elseif c == "'" then
                    inSingle = true
                    protected[i] = true
                    i = i + 1
                elseif c == '"' then
                    inDouble = true
                    protected[i] = true
                    i = i + 1
                elseif c == "<" then
                    local close = text:find(">", i, true)
                    if close then
                        local tagContent = text:sub(i + 1, close - 1)
                        local isClose = tagContent:match("^%s*/") ~= nil
                        local isSelfClose = tagContent:match("/%s*$") ~= nil
                        for j = i, close do
                            protected[j] = true
                        end
                        if isClose then
                            depth = math.max(0, depth - 1)
                        elseif not isSelfClose then
                            depth = depth + 1
                        end
                        i = close + 1
                    else
                        i = i + 1
                    end
                elseif depth > 0 then
                    protected[i] = true
                    i = i + 1
                else
                    i = i + 1
                end
            end
        end
        while index <= length do
            local slash = string.find(text, "/", index, true)
            if not slash then
                break
            end
            local before = slash > 1 and string.sub(text, slash - 1, slash - 1) or ""
            local after = slash < length and string.sub(text, slash + 1, slash + 1) or ""
            local separates = (before == "" or after == "" or after == ";"
                or before:match("%s") ~= nil or after:match("%s") ~= nil)
                and not protected[slash]
            if separates and before ~= ":" then
                pieces[#pieces + 1] = string.sub(text, start, slash - 1)
                start = slash + 1
            end
            index = slash + 1
        end
        pieces[#pieces + 1] = string.sub(text, start)
        return pieces
    end
    local function commandLines(commandText)
        local result = {}
        local function fallback(body)
            result[#result + 1] = "sendCommand(" .. quote(body) .. ")"
        end
        local function store(name, value)
            result[#result + 1] = "setVar(" .. quote(name) .. ", " .. value .. ")"
        end
        local function change(name, value, subtract)
            local operator = subtract and "-" or "+"
            result[#result + 1] = "setVar(" .. quote(name) .. ", (tonumber(getVar("
                .. quote(name) .. ")) or 0) " .. operator .. " (tonumber(" .. value .. ") or 0))"
        end
        for _, piece in ipairs(splitCommands(tostring(commandText or ""))) do
            local body = piece:match("^%s*(.-)%s*$")
            if body ~= "" then
                local name, rest = body:match("^;?%s*(%S+)%s*(.-)%s*$")
                name = (name or ""):lower()
                if name == "setvariable" or name == "setvar" then
                    local varName, valueText = rest:match("^(%S+)%s+(.+)$")
                    local value = varName and valueExpression(valueText) or nil
                    if value then
                        store(varName, value)
                    else
                        fallback(body)
                    end
                elseif name == "set" then
                    local _, stat, valueText = rest:match("^(%S+)%s+(%S+)%s+(.+)$")
                    if not stat then
                        stat, valueText = rest:match("^(%S+)%s+(.+)$")
                    end
                    local value = stat and valueExpression(valueText) or nil
                    if value then
                        store(stat, value)
                    else
                        fallback(body)
                    end
                elseif name == "changevariable" or name == "changevar" then
                    local varName, valueText = rest:match("^(%S+)%s+(.+)$")
                    local value = varName and valueExpression(valueText) or nil
                    if value then
                        change(varName, value, false)
                    else
                        fallback(body)
                    end
                elseif name == "add" or name == "subtract" then
                    local _, stat, valueText = rest:match("^(%S+)%s+(%S+)%s+(.+)$")
                    if not stat then
                        stat, valueText = rest:match("^(%S+)%s+(.+)$")
                    end
                    local value = stat and valueExpression(valueText) or nil
                    if value then
                        change(stat, value, name == "subtract")
                    else
                        fallback(body)
                    end
                elseif name == "getvariable" or name == "getvar" or name == "getstat" then
                    -- A read on its own has nothing to assign.
                else
                    fallback(body)
                end
            end
        end
        return result
    end
    local nodeBySignal = {}
    for index, node in ipairs(nodeList) do
        for _, id in ipairs(NS.getClassIds(node.part)) do
            local key = NS.signalKey(id)
            local list = nodeBySignal[key]
            if not list then
                list = {}
                nodeBySignal[key] = list
            end
            list[#list + 1] = index
        end
    end
    local function nodeOutputIds(node)
        if type(node.outputSignalIds) == "table" and #node.outputSignalIds > 0 then
            return node.outputSignalIds
        end
        return NS.getOutputSignalIds(node.data)
    end
    local function childrenOfSignal(id, selfIndex)
        local list = {}
        if id == nil or tostring(id) == "" then
            return list
        end
        for _, index in ipairs(nodeBySignal[NS.signalKey(id)] or {}) do
            if index ~= selfIndex then
                list[#list + 1] = index
            end
        end
        return list
    end
    -- Directed downstream links. Each parentless root (an event or an action
    -- with no input) becomes its own function, so two events that share a
    -- downstream block do not run each other's branches when either fires.
    local childrenByNode = {}
    for index, node in ipairs(nodeList) do
        local list = {}
        local seen = {}
        for _, id in ipairs(nodeOutputIds(node)) do
            if tostring(id) ~= "" then
                for _, childIndex in ipairs(childrenOfSignal(id, index)) do
                    if not seen[childIndex] then
                        seen[childIndex] = true
                        list[#list + 1] = childIndex
                    end
                end
            end
        end
        childrenByNode[index] = list
    end
    local hasParent = {}
    for index = 1, #nodeList do
        for _, childIndex in ipairs(childrenByNode[index]) do
            hasParent[childIndex] = true
        end
    end
    local function collectDownstream(root)
        local members, queue = {}, { root }
        local seen = { [root] = true }
        local head = 1
        while head <= #queue do
            local index = queue[head]
            head = head + 1
            members[#members + 1] = index
            for _, childIndex in ipairs(childrenByNode[index]) do
                if not seen[childIndex] then
                    seen[childIndex] = true
                    queue[#queue + 1] = childIndex
                end
            end
        end
        return members
    end
    local trees = {}
    local covered = {}
    for index = 1, #nodeList do
        if not hasParent[index] then
            covered[index] = true
            trees[#trees + 1] = { root = index }
        end
    end
    -- Cycles and orphaned loops have no parentless root: each leftover node
    -- still gets its own tree and its event binding.
    for index = 1, #nodeList do
        if not covered[index] then
            local members = collectDownstream(index)
            for _, memberIndex in ipairs(members) do
                covered[memberIndex] = true
            end
            trees[#trees + 1] = { root = index }
        end
    end
    local eventParams = {
        [1] = "player, hit",
        [3] = "player",
        [4] = "player",
        [5] = "player",
        [6] = "player, character",
        [7] = "player",
        [8] = "player, message",
    }
    local function walkNode(index, indent, visited, out)
        if visited[index] then
            return
        end
        visited[index] = true
        local node = nodeList[index]
        local data = type(node.data) == "table" and node.data or {}
        local opcode = tonumber(data[1])
        local function addLine(text)
            out[#out + 1] = indent .. text
        end
        local function walkSignal(id, childIndent)
            if id ~= nil and tostring(id) ~= "" then
                out[#out + 1] = childIndent .. emitCall(id, "")
            end
            for _, childIndex in ipairs(childrenOfSignal(id, index)) do
                walkNode(childIndex, childIndent, visited, out)
            end
        end
        local function walkOutputs(childIndent)
            for _, id in ipairs(nodeOutputIds(node)) do
                walkSignal(id, childIndent)
            end
        end
        if opcode == 1 or opcode == 3 or opcode == 4 or opcode == 5 or opcode == 6 or opcode == 7 or opcode == 8 then
            walkOutputs(indent)
        elseif opcode == 101 then
            local commandText = tostring(data[2] or "")
            if commandText ~= "" then
                for _, line in ipairs(commandLines(commandText)) do
                    addLine(line)
                end
            end
            walkOutputs(indent)
        elseif opcode == 102 then
            local delay = tonumber(data[2]) or 0
            if delay > 0 then
                addLine("task.wait(" .. tostring(delay) .. ")")
            end
            if data[3] ~= nil and tostring(data[3]) ~= "" then
                walkSignal(data[3], indent)
            else
                walkOutputs(indent)
            end
        elseif opcode == 103 then
            local steps = type(data[2]) == "table" and data[2] or {}
            if #steps == 0 then
                walkOutputs(indent)
            else
                for _, step in ipairs(steps) do
                    if type(step) == "table" then
                        local delay = tonumber(step[1]) or 0
                        if delay > 0 then
                            addLine("task.wait(" .. tostring(delay) .. ")")
                        end
                        walkSignal(step[2], indent)
                    end
                end
            end
        elseif opcode == 104 then
            local maxUses = tonumber(data[3]) or 1
            local window = tonumber(data[4]) or 1
            local outputs = nodeOutputIds(node)
            local primary = data[2] ~= nil and tostring(data[2]) ~= "" and data[2] or nil
            local key = primary or outputs[1] or ("rate_" .. tostring(index))
            addLine("if canRun(" .. quote(NS.signalKey(key))
                .. ", " .. tostring(maxUses) .. ", " .. tostring(window) .. ") then")
            if primary then
                walkSignal(primary, indent .. "    ")
            end
            for _, id in ipairs(outputs) do
                if not primary or NS.signalKey(id) ~= NS.signalKey(primary) then
                    walkSignal(id, indent .. "    ")
                end
            end
            addLine("end")
        elseif opcode == 105 then
            local chance = tonumber(data[4]) or 50
            addLine("if math.random(1, 100) <= " .. tostring(chance) .. " then")
            walkSignal(data[2], indent .. "    ")
            local hasElse = false
            for _, childIndex in ipairs(childrenOfSignal(data[3], index)) do
                if not visited[childIndex] then
                    hasElse = true
                    break
                end
            end
            if hasElse then
                addLine("else")
                walkSignal(data[3], indent .. "    ")
            end
            addLine("end")
        elseif opcode == 108 then
            local varName = tostring(data[2] == nil and "var" or data[2])
            local operator = GATE_OPERATORS[tonumber(data[5]) or 0] or "=="
            local leftExpr = "getVar(" .. quote(varName) .. ")"
            local rightText = tostring(data[3] == nil and "" or data[3])
            local rightExpr = valueExpression(rightText) or quote(rightText)
            addLine("local left = " .. leftExpr)
            addLine("local right = " .. rightExpr)
            if operator == "==" then
                addLine("if sameValue(left, right) then")
            else
                addLine("if tonumber(left) ~= nil and tonumber(right) ~= nil and tonumber(left) "
                    .. operator .. " tonumber(right) then")
            end
            walkSignal(data[6], indent .. "    ")
            local hasElse = false
            for _, childIndex in ipairs(childrenOfSignal(data[7], index)) do
                if not visited[childIndex] then
                    hasElse = true
                    break
                end
            end
            if hasElse then
                addLine("else")
                walkSignal(data[7], indent .. "    ")
            end
            addLine("end")
        elseif opcode == 200 then
            local buttons = type(data[3]) == "table" and data[3] or {}
            for buttonIndex, button in ipairs(buttons) do
                if type(button) == "table" and button.sI ~= nil then
                    local label = tostring(button.t or ("Button " .. buttonIndex)):gsub("[\r\n]+", " ")
                    addLine("-- GUI button " .. quote(label) .. " emits " .. signal(button.sI))
                    walkSignal(button.sI, indent)
                end
            end
        else
            local outputs = nodeOutputIds(node)
            if #outputs == 0 then
                addLine("-- no output signal")
            else
                walkOutputs(indent)
            end
        end
    end
    local function addBindings(rootIndex, fnName)
        local node = nodeList[rootIndex]
        local data = type(node.data) == "table" and node.data or {}
        local opcode = tonumber(data[1])
        if opcode == 1 then
            local sourceId = nil
            for _, id in ipairs(NS.getClassIds(node.part)) do
                sourceId = NS.signalKey(id)
                break
            end
            if sourceId == nil and data[2] ~= nil then
                sourceId = NS.signalKey(data[2])
            end
            if sourceId == nil then
                add("-- TouchEvent has no source id, so it cannot be bound.")
            else
                add("onTouch(" .. quote(sourceId) .. ", " .. fnName .. ")")
            end
        elseif opcode == 3 then
            add("onJoin(" .. fnName .. ")")
        elseif opcode == 4 then
            add("onLeave(" .. fnName .. ")")
        elseif opcode == 5 then
            add("onDeath(" .. fnName .. ")")
        elseif opcode == 6 then
            add("onSpawn(" .. fnName .. ")")
        elseif opcode == 7 then
            if data[2] == nil then
                add("-- PromptEvent has no prompt class, so it cannot be bound.")
            else
                add("onPrompt(" .. quote(tostring(data[2])) .. ", " .. fnName .. ")")
            end
        elseif opcode == 8 then
            add("onChat(" .. fnName .. ")")
        end
    end
    for treeIndex, tree in ipairs(trees) do
        local rootIndex = tree.root
        local rootData = type(nodeList[rootIndex].data) == "table" and nodeList[rootIndex].data or {}
        local singleEvent = eventParams[tonumber(rootData[1])]
        local visited, body = {}, {}
        walkNode(rootIndex, "    ", visited, body)
        local fnName = "tree_" .. treeIndex
        add("")
        add("-- Tree " .. treeIndex .. ": root " .. tostring(nodeList[rootIndex].part and nodeList[rootIndex].part:GetFullName() or "?") .. " (" .. tostring(#body) .. " steps)")
        if singleEvent then
            add("local function " .. fnName .. "(" .. singleEvent .. ")")
        else
            add("local function " .. fnName .. "()")
        end
        add("    local ok, err = pcall(function()")
        if #body == 0 then
            add("        -- empty tree")
        else
            for _, line in ipairs(body) do
                add("    " .. line)
            end
        end
        add("    end)")
        add("    if not ok then")
        add("        warn(\"MAS graph " .. fnName .. " failed: \" .. tostring(err))")
        add("    end")
        add("end")
        addBindings(rootIndex, fnName)
    end
    add("")
    add("return stop")
    return table.concat(lines, "\n") .. "\n"
end
local EMPTY_IDS = {}
local decodedClassIdCache = setmetatable({}, {__mode = "k"})
local classIdsCache = setmetatable({}, {__mode = "k"})
local outputSignalIdsCache = setmetatable({}, {__mode = "k"})
-- ClassId is a JSON string attribute, so every reader used to decode it again.
-- Decode once per attribute value and share the result.
function NS.decodeClassId(part)
    local raw = part:GetAttribute("ClassId")
    if raw == nil then
        return nil
    end
    local cached = decodedClassIdCache[part]
    if cached and cached.raw == raw then
        return cached.decoded
    end
    local decoded = raw
    if type(raw) == "string" then
        local ok, value = pcall(function()
            return HttpService:JSONDecode(raw)
        end)
        if ok then
            decoded = value
        end
    end
    decodedClassIdCache[part] = {raw = raw, decoded = decoded}
    return decoded
end
function NS.countClassIds(part)
    local classId = NS.decodeClassId(part)
    if classId == nil then
        return 0
    end
    if type(classId) == "table" then
        local count = #classId
        if count > 0 then
            return count
        end
        for _ in pairs(classId) do
            count = count + 1
        end
        return count
    end
    return 1
end
function NS.getClassIds(part)
    if part == nil then
        return EMPTY_IDS
    end
    local okRaw, raw = pcall(function()
        return part:GetAttribute("ClassId")
    end)
    if not okRaw or raw == nil then
        return EMPTY_IDS
    end
    -- Several readers ask for the same ids during one refresh (ports, wires,
    -- graph, validation). Build the list once per attribute value.
    local cached = classIdsCache[part]
    if cached and cached.raw == raw then
        return cached.ids
    end
    local classId = NS.decodeClassId(part)
    if classId == nil then
        classIdsCache[part] = {raw = raw, ids = EMPTY_IDS}
        return EMPTY_IDS
    end
    local ids = {}
    if type(classId) == "table" then
        for _, id in pairs(classId) do
            ids[#ids + 1] = tostring(id)
        end
    else
        ids[1] = tostring(classId)
    end
    classIdsCache[part] = {raw = raw, ids = ids}
    return ids
end
function NS.countSignalIds(value)
    if type(value) == "table" then
        local count = 0
        for _, item in pairs(value) do
            count += NS.countSignalIds(item)
        end
        return count
    elseif type(value) == "number" or (type(value) == "string" and value:match("^%d+$")) then
        return 1
    end
    return 0
end
function NS.getPortCounts(part, data)
    local opcode = type(data) == "table" and tonumber(data[1])
    local classIdCount = NS.countClassIds(part)
    if opcode == 1 then
        return 1, 1
    elseif opcode == 3 or opcode == 4 or opcode == 5 or opcode == 6 or opcode == 8 then
        return 0, 1
    elseif opcode == 7 then
        return 0, 1
    elseif opcode == 101 then
        return classIdCount, 0
    elseif opcode == 102 or opcode == 104 then
        return classIdCount, 1
    elseif opcode == 103 then
        local steps = type(data[2]) == "table" and #data[2] or tonumber(data[3]) or 0
        return classIdCount, steps
    elseif opcode == 105 then
        return classIdCount, 2
    elseif opcode == 106 or opcode == 107 then
        local count = 0
        for index = 2, #data do
            count += NS.countSignalIds(data[index])
        end
        return 0, count
    elseif opcode == 108 then
        return classIdCount, 2
    end
    return 0, 0
end
function NS.getOutputSignalIds(data)
    if type(data) ~= "table" then
        return EMPTY_IDS
    end
    -- The decoded payload is immutable and cached, so its extracted ids stay
    -- valid until the Inserted value changes and a new table replaces it.
    local cached = outputSignalIdsCache[data]
    if cached then
        return cached
    end
    local opcode = tonumber(data[1])
    local ids = {}
    local function add(id)
        if id ~= nil then
            ids[#ids + 1] = tostring(id)
        end
    end
    if opcode == 1 then
        add(data[3])
    elseif opcode == 3 or opcode == 4 or opcode == 5 or opcode == 6 or opcode == 8 then
        add(data[2])
    elseif opcode == 7 then
        add(data[3])
    elseif opcode == 102 then
        add(data[3])
    elseif opcode == 103 and type(data[2]) == "table" then
        for _, step in ipairs(data[2]) do
            if type(step) == "table" then
                add(step[2])
            end
        end
    elseif opcode == 104 then
        add(data[2])
    elseif opcode == 105 then
        add(data[2])
        add(data[3])
    elseif opcode == 106 or opcode == 107 then
        -- GUI-style blocks can expose one or more signal IDs anywhere in their payload.
        local function addPayload(value)
            if type(value) == "table" then
                for _, item in pairs(value) do
                    addPayload(item)
                end
            elseif type(value) == "number" or (type(value) == "string" and value:match("^%d+$")) then
                add(value)
            end
        end
        for index = 2, #data do
            addPayload(data[index])
        end
    elseif opcode == 108 then
        add(data[6])
        add(data[7])
    end
    outputSignalIdsCache[data] = ids
    return ids
end
-- Logic blocks answer to a numeric id; the port connectors keep it as a string
-- attribute. Normalise before comparing or firing anything.
function NS.signalKey(id)
    local text = tostring(id)
    local number = tonumber(text)
    if number and number == math.floor(number) then
        return string.format("%d", number)
    end
    return text
end
-- Ids the graph can fire come in two shapes: HD Admin gui signals, which are
-- text, and numbered block ids. Anything else is refused up front.
function NS.canFireSignal(id)
    local key = NS.signalKey(id)
    return key ~= "" and (tonumber(key) ~= nil or not key:match("^%s*$"))
end
-- Collect every onClick/onInputBegan/onInputEnded connection for one id. Both
-- the connection object (what getconnections returns) and the bare callback
-- are accepted, because some setups only hand back the function.
function NS.collectSignalCallbacks(id)
    local getconnections = getconnections
    if type(getconnections) ~= "function" then
        return nil
    end
    local gui = game:GetService("Players").LocalPlayer:FindFirstChild("PlayerGui")
    if not gui then
        return {}
    end
    local wanted = NS.signalKey(id)
    local found, seen = {}, {}
    for _, object in ipairs(gui:GetDescendants()) do
        local raw = object:GetAttribute("SignalId")
        if raw ~= nil and NS.signalKey(raw) == wanted then
            for _, name in ipairs({"onClick", "onInputBegan", "onInputEnded"}) do
                local ok, connections = pcall(getconnections, object[name])
                if ok and type(connections) == "table" then
                    for _, connection in ipairs(connections) do
                        if not seen[connection] then
                            seen[connection] = true
                            found[#found + 1] = connection
                        end
                    end
                end
            end
        end
    end
    return found
end
-- Fire one id and report how many listeners answered. The temporary node the
-- graph builds passes through here, and so does the generic call-entry box, so
-- this is the single place that knows how a click is delivered.
function NS.fireSignalId(id)
    local key = NS.signalKey(id)
    if key == "" then
        return 0, "no id"
    end
    local connections = NS.collectSignalCallbacks(key)
    if connections == nil then
        return 0, "needs getconnections"
    end
    if #connections == 0 then
        return 0, "no listener for " .. key
    end
    local clicked = 0
    for _, connection in ipairs(connections) do
        local fired = false
        local function click()
            if type(connection) == "function" then
                connection()
            elseif type(connection) == "table" then
                if type(connection.Fire) == "function" then
                    connection:Fire()
                elseif type(connection.func) == "function" then
                    connection.func()
                else
                    return
                end
            else
                return
            end
            fired = true
        end
        pcall(click)
        if fired then
            clicked = clicked + 1
        end
    end
    return clicked, clicked > 0 and "clicked" or "listeners refused the call"
end
-- ClassId rule for the graph: only whole numbers from 1 through 9999 count.
-- Zero, negatives, decimals, text and ids above 9999 are ignored when ids are
-- counted as used or listed as vacant.
function NS.classIdNumber(value)
    local kind = type(value)
    local number
    if kind == "number" then
        number = value
    elseif kind == "string" then
        number = tonumber(value)
    else
        return nil
    end
    if number == nil or number ~= number then
        return nil
    end
    if number ~= math.floor(number) then
        return nil
    end
    number = math.floor(number)
    if number < 1 or number > 9999 then
        return nil
    end
    return number
end
-- Turn an occupied-id map into sorted {first, last} intervals inside the
-- allowed range. A single free id becomes {id, id}.
function NS.vacantClassIdIntervals(occupied, low, high)
    low = low or 1
    high = high or 9999
    local used = {}
    for key in pairs(occupied or {}) do
        local number = NS.classIdNumber(key)
        if number then
            used[number] = true
        end
    end
    local intervals, start = {}, nil
    for id = low, high do
        if used[id] then
            if start then
                intervals[#intervals + 1] = {start, id - 1}
                start = nil
            end
        elseif not start then
            start = id
        end
    end
    if start then
        intervals[#intervals + 1] = {start, high}
    end
    return intervals
end
-- Interval text for the vacancy panel: "1-9100, 9102-9999".
function NS.formatClassIdIntervals(intervals)
    local rows = {}
    for _, span in ipairs(intervals or {}) do
        if span[1] == span[2] then
            rows[#rows + 1] = tostring(span[1])
        else
            rows[#rows + 1] = tostring(span[1]) .. "-" .. tostring(span[2])
        end
    end
    return table.concat(rows, ", ")
end
-- Ids the graph already uses: every part ClassId plus every graph output
-- signal. Only whole numbers in 1-9999 are kept.
function NS.collectOccupiedClassIds(parts, graphNodes)
    local used, seenParts = {}, {}
    local function claim(id)
        local number = NS.classIdNumber(id)
        if number then
            used[number] = true
        end
    end
    local function claimPart(part)
        if part and part.GetAttribute and not seenParts[part] then
            seenParts[part] = true
            for _, id in ipairs(NS.getClassIds(part)) do
                claim(id)
            end
        end
    end
    for _, part in ipairs(parts or {}) do
        claimPart(part)
    end
    for _, node in ipairs(graphNodes or {}) do
        claimPart(node.part)
        for _, id in ipairs(node.outputSignalIds or {}) do
            claim(id)
        end
    end
    return used
end
-- The lowest whole id in 1-9999 nobody in the live graph is using. An id
-- counts as taken when a block listens on it (ClassId) or emits it (output
-- signal). Returns nil when every id in the range is taken.
function NS.nextVacantSignalId(graphNodes, parts)
    local used = NS.collectOccupiedClassIds(parts, graphNodes)
    for candidate = 1, 9999 do
        if not used[candidate] then
            return candidate
        end
    end
    return nil
end
function NS.findMatchingInputs(parts, dataByPart, sequencerWiresEnabled, buildTargets)
    local sourcesBySignal = {}
    for _, part in ipairs(parts) do
        local data = dataByPart and dataByPart[part] or NS.getData(part)
        for _, signalId in ipairs(NS.getOutputSignalIds(data)) do
            local sources = sourcesBySignal[signalId]
            if not sources then
                sources = {}
                sourcesBySignal[signalId] = sources
            end
            sources[#sources + 1] = part
        end
    end
    local matches = {}
    -- Wire creation needs the same input targets the port pass already reads.
    -- Build that map here so the wire sync can skip a second full scan.
    local targetsBySignal = {}
    for _, part in ipairs(parts) do
        local partMatches
        local data = dataByPart and dataByPart[part] or NS.getData(part)
        local opcode = type(data) == "table" and tonumber(data[1])
        if opcode ~= 106 and opcode ~= 107 then
            local seenInputs = {}
            for _, signalId in ipairs(NS.getClassIds(part)) do
                if not seenInputs[signalId] then
                    seenInputs[signalId] = true
                    local sources = sourcesBySignal[signalId]
                    if not partMatches then
                        partMatches = {}
                    end
                    partMatches[#partMatches + 1] = {
                        signalId = signalId,
                        source = sources and sources[1] or nil,
                    }
                    if buildTargets ~= false and data and (opcode ~= 103 or sequencerWiresEnabled) then
                        local targets = targetsBySignal[signalId]
                        if not targets then
                            targets = {}
                            targetsBySignal[signalId] = targets
                        end
                        targets[#targets + 1] = part
                    end
                end
            end
        end
        if partMatches then
            matches[part] = partMatches
        end
    end
    return matches, targetsBySignal
end
function NS.getClassIdText(part)
    local classId = part:GetAttribute("ClassId")
    if classId == nil then
        return nil
    end
    return "ClassId=" .. tostring(classId)
end
function NS.buildLabelDescription(part, data)
    local description = parse(data)
    if settings.showClassId then
        local classIdText = NS.getClassIdText(part)
        if classIdText then
            description = description .. "\n" .. classIdText
        end
    end
    return description
end
local COLORS = {
    [1] = Color3.fromRGB(170, 75, 75),
    [5] = Color3.fromRGB(170, 75, 75),
    [6] = Color3.fromRGB(170, 75, 75),
    [7] = Color3.fromRGB(210, 130, 55),
    [8] = Color3.fromRGB(170, 75, 75),
    [101] = Color3.fromRGB(45, 145, 85),
    [102] = Color3.fromRGB(55, 115, 205),
    [103] = Color3.fromRGB(145, 90, 190),
    [104] = Color3.new(1, 0.6, 0),
    [105] = Color3.new(0.8, 0, 1),
    [108] = Color3.fromRGB(225, 185, 55)
}
function NS.labelTitleText(name, opcode, style)
    if style == "Compact" then
        return name .. "  •  " .. NS.labelShortName(opcode)
    end
    return name
end
function NS.labelBadgeColor(color)
    return Color3.new(color.R * 0.42, color.G * 0.42, color.B * 0.42)
end
function NS.labelBillboardSize(style)
    local meta = LABEL_STYLES[style] or LABEL_STYLES.Detailed
    local labelScale = settings.labelScale
    return UDim2.new(4 * labelScale, 0, meta.height * labelScale, 0)
end
function NS.labelBillboardOffset(style)
    local meta = LABEL_STYLES[style] or LABEL_STYLES.Detailed
    local labelScale = settings.labelScale
    -- Keep the bottom edge at the old height while taller badge cards grow up.
    return Vector3.new(0, (2 + (meta.height - 1) * 0.5) * labelScale, 0)
end
function NS.createGui(part, titleText, description, color, opcode)
    local existing = part:FindFirstChild("LogicBlockGui")
    if existing then
        existing:Destroy()
    end
    local style = NS.currentLabelStyle()
    local billboard = Instance.new("BillboardGui")
    billboard.Name = "LogicBlockGui"
    billboard.Adornee = part
    billboard.Size = NS.labelBillboardSize(style)
    billboard.StudsOffset = NS.labelBillboardOffset(style)
    billboard.AlwaysOnTop = true
    local frame = Instance.new("Frame")
    frame.Size = UDim2.new(1, 0, 1, 0)
    frame.BackgroundColor3 = color or COLORS[1]
    frame.BackgroundTransparency = settings.labelBackgroundTransparency
    frame.Parent = billboard
    local title = Instance.new("TextLabel")
    title.BackgroundTransparency = 1
    title.TextColor3 = Color3.fromRGB(15, 15, 15)
    title.TextScaled = true
    title.Font = Enum.Font.Code
    title.Text = NS.labelTitleText(titleText, opcode, style)
    title.Parent = frame
    local detail = Instance.new("TextLabel")
    detail.BackgroundTransparency = 1
    detail.TextColor3 = Color3.fromRGB(15, 15, 15)
    detail.TextScaled = true
    detail.Font = Enum.Font.Code
    detail.Text = description
    detail.Parent = frame
    local badge, badgeText, accent
    if style == "Compact" then
        title.Size = UDim2.new(1, 0, 1, 0)
        detail.Visible = false
    elseif style == "Minimal" then
        frame.BackgroundTransparency = 1
        title.Position = UDim2.new(0.045, 0, 0, 0)
        title.Size = UDim2.new(0.955, 0, 1, 0)
        title.TextColor3 = Color3.fromRGB(245, 246, 250)
        title.TextStrokeColor3 = Color3.fromRGB(8, 8, 10)
        title.TextStrokeTransparency = 0.15
        detail.Visible = false
        accent = Instance.new("Frame")
        accent.Size = UDim2.new(0.018, 0, 1, 0)
        accent.BackgroundColor3 = color or COLORS[1]
        accent.BorderSizePixel = 0
        accent.Parent = frame
    elseif style == "Badge" then
        badge = Instance.new("Frame")
        badge.Size = UDim2.new(1, 0, 0.25, 0)
        badge.BackgroundColor3 = NS.labelBadgeColor(color or COLORS[1])
        badge.BorderSizePixel = 0
        badge.Parent = frame
        badgeText = Instance.new("TextLabel")
        badgeText.Size = UDim2.new(1, -6, 1, 0)
        badgeText.Position = UDim2.new(0, 3, 0, 0)
        badgeText.BackgroundTransparency = 1
        badgeText.Text = NS.labelShortName(opcode)
        badgeText.TextColor3 = Color3.fromRGB(255, 255, 255)
        badgeText.TextScaled = true
        badgeText.Font = Enum.Font.Code
        badgeText.Parent = badge
        title.Position = UDim2.new(0, 0, 0.25, 0)
        title.Size = UDim2.new(1, 0, 0.32, 0)
        detail.Position = UDim2.new(0, 0, 0.57, 0)
        detail.Size = UDim2.new(1, 0, 0.43, 0)
    else
        title.Size = UDim2.new(1, 0, 0.5, 0)
        detail.Position = UDim2.new(0, 0, 0.5, 0)
        detail.Size = UDim2.new(1, 0, 0.5, 0)
    end
    billboard.Parent = part
    return {
        billboard = billboard,
        frame = frame,
        title = title,
        detail = detail,
        badge = badge,
        badgeText = badgeText,
        accent = accent,
        style = style,
    }
end
function NS.clearConnectors(parts)
    local oldWires = workspace:FindFirstChild("MAS_VisualWires")
    if oldWires then
        oldWires:Destroy()
    end
    for _, part in ipairs(parts) do
        for _, child in ipairs(part:GetChildren()) do
            local name = child.Name
            if name:sub(1, #"WireConnector_") == "WireConnector_" or name:sub(1, #"MAS_WireAttachment") == "MAS_WireAttachment" then
                child:Destroy()
            end
        end
    end
end
function NS.removeWirePorts(part, state)
    if state then
        for _, port in ipairs(state.outputs) do
            if port.Parent then
                port:Destroy()
            end
        end
        for _, port in ipairs(state.inputs) do
            if port.Parent then
                port:Destroy()
            end
        end
    end
    if part then
        for _, child in ipairs(part:GetChildren()) do
            local name = child.Name
            if name:sub(1, #"WireConnector_") == "WireConnector_"
                or name:sub(1, #"MAS_WireAttachment") == "MAS_WireAttachment" then
                child:Destroy()
            end
        end
    end
end
function NS.destroyWireLink(link)
    for _, inst in ipairs({link.sourceAttachment, link.targetAttachment, link.beam, link.marker}) do
        if inst and inst.Parent then
            inst:Destroy()
        end
    end
end
function NS.clearWireConnectors()
    local linksByKey = NS.wireLinksByKey
    for key, link in pairs(linksByKey) do
        NS.destroyWireLink(link)
        linksByKey[key] = nil
    end
    table.clear(NS.wireLinkList)
    local ports = NS.wirePorts
    for part, state in pairs(ports) do
        NS.removeWirePorts(part, state)
        ports[part] = nil
    end
    local oldWires = workspace:FindFirstChild("MAS_VisualWires")
    if oldWires then
        oldWires:Destroy()
    end
    NS.wireFolder = nil
end
NS.startWireLoop = function()
    NS.wireLoopRunning = true
    local links = NS.wireLinkList
    local SHADES = 16
    local cyan = Color3.fromRGB(0, 255, 255)
    local green = Color3.fromRGB(80, 255, 120)
    local cycle = 1.5
    local shadeColors = {}
    local shadeBeams = {}
    for shade = 1, SHADES do
        local color = cyan:Lerp(green, (shade - 1) / (SHADES - 1))
        shadeColors[shade] = color
        shadeBeams[shade] = ColorSequence.new(color)
    end
    local markerParts = {}
    local markerCFrames = {}
    local bulkMove = workspace.BulkMoveTo
    task.spawn(function()
        local colorTick = 0
        while #links > 0 do
            local now = os.clock()
            colorTick += 1
            local updateColors = colorTick % 3 == 0
            local moved = 0
            local count = #links
            for index = 1, count do
                local link = links[index]
                local marker = link.marker
                if marker and marker.Parent then
                    local elapsed = now - link.startTime
                    local position = link.sourceAttachment.WorldPosition:Lerp(
                        link.targetAttachment.WorldPosition, (elapsed % cycle) / cycle)
                    if bulkMove then
                        moved += 1
                        markerParts[moved] = marker
                        markerCFrames[moved] = CFrame.new(position)
                    else
                        marker.Position = position
                    end
                    if updateColors then
                        local phase = (math.sin(elapsed * math.pi / cycle - math.pi / 2) + 1) / 2
                        local shade = math.clamp(math.floor(phase * (SHADES - 1) + 0.5) + 1, 1, SHADES)
                        if shade ~= link.shade then
                            link.shade = shade
                            link.beam.Color = shadeBeams[shade]
                            marker.Color = shadeColors[shade]
                            if link.arrow then
                                link.arrow.TextColor3 = shadeColors[shade]
                            end
                        end
                    end
                end
            end
            if bulkMove and moved > 0 then
                bulkMove(workspace, markerParts, markerCFrames, Enum.BulkMoveMode.FireCFrameChanged)
            end
            if moved < #markerParts then
                for index = moved + 1, #markerParts do
                    markerParts[index] = nil
                    markerCFrames[index] = nil
                end
            end
            NS.perf.wireLoopMs = (os.clock() - now) * 1000
            task.wait(0.03)
        end
        NS.wireLoopRunning = false
    end)
end
-- Inputs and outputs used to sit exactly on the block centre-- Inputs and outputs used to sit exactly on the block centre, so every port of
-- a block rendered as one overlapping blob. Keep a tight two-row cluster in the
-- middle of the block instead: outputs on one row, inputs on the other.
function NS.portCFrame(part, side, index, count)
    local spacing = 0.42
    local lateral = (index - (count + 1) / 2) * spacing
    return part.CFrame * CFrame.new(side * 0.24, 0, lateral)
end
function NS.buildWirePorts(part, data, inputCount, outputCount, partInputs, outputSignalIds)
    local outputs, inputs = {}, {}
    local outBySignal, inBySignal = {}, {}
    local opcode = tonumber(data[1])
    for index = 1, outputCount do
        local output = Instance.new("Part")
        if opcode == 103 then
            output.Name = "WireConnector_Step_" .. index
        elseif opcode == 105 or opcode == 108 then
            output.Name = "WireConnector_" .. (index == 1 and "True" or "False")
        else
            output.Name = "WireConnector_Out_" .. index
        end
        output.Size = Vector3.new(0.2, 0.2, 0.2)
        output.Color = Color3.fromRGB(50, 200, 50)
        output.Material = Enum.Material.Neon
        output.Anchored = true
        output.CanCollide = false
        output.CanQuery = false
        output.CFrame = NS.portCFrame(part, 1, index, outputCount)
        local signalId = outputSignalIds[index]
        if signalId ~= nil then
            local key = tostring(signalId)
            output:SetAttribute("SignalId", key)
            if outBySignal[key] == nil then
                outBySignal[key] = output
            end
        end
        output.Parent = part
        outputs[index] = output
    end
    for index = 1, inputCount do
        local match = partInputs[index]
        local input = Instance.new("Part")
        input.Name = "WireConnector_In_" .. index
        input.Shape = Enum.PartType.Ball
        input.Size = Vector3.new(0.4, 0.4, 0.4)
        input.Color = Color3.fromRGB(0, 255, 255)
        input.Material = Enum.Material.Neon
        input.Anchored = true
        input.CanCollide = false
        input.CanQuery = false
        input.CFrame = NS.portCFrame(part, -1, index, inputCount)
        if match then
            local key = tostring(match.signalId)
            input:SetAttribute("SignalId", key)
            if inBySignal[key] == nil then
                inBySignal[key] = input
            end
        end
        input.Parent = part
        inputs[index] = input
    end
    return {
        inputs = inputs,
        outputs = outputs,
        inBySignal = inBySignal,
        outBySignal = outBySignal,
    }
end
function NS.syncWires(parts, sequencerWiresEnabled, dataByPart)
    local folder = workspace:FindFirstChild("MAS_VisualWires")
    if NS.wireFolder and folder ~= NS.wireFolder then
        -- The folder vanished outside this script: drop the tracked shells and
        -- build again from a clean slate.
        NS.clearWireConnectors()
        folder = nil
    end
    if not folder then
        folder = Instance.new("Folder")
        folder.Name = "MAS_VisualWires"
        folder.Parent = workspace
    end
    NS.wireFolder = folder
    local matchingInputs, targetsBySignal = NS.findMatchingInputs(parts, dataByPart, sequencerWiresEnabled)
    local portsByPart = NS.wirePorts
    local active = {}
    for _, part in ipairs(parts) do
        local data = dataByPart[part] or NS.getData(part)
        if data then
            local opcode = tonumber(data[1])
            local inputCount, outputCount = NS.getPortCounts(part, data)
            if opcode == 103 and not sequencerWiresEnabled then
                inputCount, outputCount = 0, 0
            end
            local partInputs = matchingInputs[part] or EMPTY_IDS
            local outputSignalIds = NS.getOutputSignalIds(data)
            local state = portsByPart[part]
            local same = state ~= nil and state.opcode == opcode
                and state.inputCount == inputCount and state.outputCount == outputCount
            if same then
                local outIds = state.outIds
                for index = 1, outputCount do
                    if outIds[index] ~= outputSignalIds[index] then
                        same = false
                        break
                    end
                end
            end
            if same then
                local inIds = state.inIds
                for index = 1, inputCount do
                    local match = partInputs[index]
                    local want = match and match.signalId or nil
                    if inIds[index] ~= want then
                        same = false
                        break
                    end
                end
            end
            if not same then
                if state then
                    NS.removeWirePorts(part, state)
                    portsByPart[part] = nil
                    state = nil
                else
                    -- Clear port parts left by an earlier run before building.
                    for _, child in ipairs(part:GetChildren()) do
                        local childName = child.Name
                        if childName:sub(1, #"WireConnector_") == "WireConnector_" then
                            child:Destroy()
                        end
                    end
                end
                -- Keep a state even with zero ports: links without a port parent
                -- attach to the block itself, and cleanup needs to find them.
                local newState = NS.buildWirePorts(part, data, inputCount, outputCount, partInputs, outputSignalIds)
                newState.opcode = opcode
                newState.inputCount = inputCount
                newState.outputCount = outputCount
                local outIds = {}
                for index = 1, outputCount do
                    outIds[index] = outputSignalIds[index]
                end
                local inIds = {}
                for index = 1, inputCount do
                    local match = partInputs[index]
                    inIds[index] = match and match.signalId or nil
                end
                newState.outIds = outIds
                newState.inIds = inIds
                newState.frame = part.CFrame
                state = newState
                portsByPart[part] = state
            elseif state.frame ~= part.CFrame then
                -- The block moved: move its existing ports with it.
                state.frame = part.CFrame
                for index = 1, state.outputCount do
                    state.outputs[index].CFrame = NS.portCFrame(part, 1, index, state.outputCount)
                end
                for index = 1, state.inputCount do
                    state.inputs[index].CFrame = NS.portCFrame(part, -1, index, state.inputCount)
                end
            end
            active[part] = true
        end
    end
    for part, state in pairs(portsByPart) do
        if not active[part] then
            NS.removeWirePorts(part, state)
            portsByPart[part] = nil
        end
    end
    local linksByKey = NS.wireLinksByKey
    local list = NS.wireLinkList
    NS.wireSyncToken += 1
    local token = NS.wireSyncToken
    local width = settings.wireWidth
    local widthChanged = NS.wireModeWidth ~= width
    NS.wireModeWidth = width
    local animate = settings.wireAnimation
    local serial = NS.wireSerial
    local function addLink(outParent, inParent, outputId)
        local key = NS.wirePartId(outParent) .. "|" .. NS.wirePartId(inParent) .. "|" .. outputId
        local link = linksByKey[key]
        if link and not link.beam.Parent then
            NS.destroyWireLink(link)
            linksByKey[key] = nil
            link = nil
        end
        if not link then
            serial += 1
            local sourceAttachment = Instance.new("Attachment")
            sourceAttachment.Name = "MAS_WireAttachment_Out_" .. serial
            sourceAttachment.Position = Vector3.zero
            sourceAttachment.Parent = outParent
            local targetAttachment = Instance.new("Attachment")
            targetAttachment.Name = "MAS_WireAttachment_In_" .. serial
            targetAttachment.Position = Vector3.zero
            targetAttachment.Parent = inParent
            local beam = Instance.new("Beam")
            beam.Name = "SignalWire_" .. serial
            beam.Attachment0 = sourceAttachment
            beam.Attachment1 = targetAttachment
            beam.Width0 = width
            beam.Width1 = width
            beam.FaceCamera = true
            beam.LightEmission = 1
            beam.Color = ColorSequence.new(Color3.fromRGB(0, 255, 255))
            beam.Parent = folder
            link = {
                key = key,
                serial = serial,
                beam = beam,
                sourceAttachment = sourceAttachment,
                targetAttachment = targetAttachment,
                startTime = os.clock(),
                shade = 1,
            }
            linksByKey[key] = link
        elseif widthChanged then
            link.beam.Width0 = width
            link.beam.Width1 = width
        end
        if animate then
            if link.marker and not link.marker.Parent then
                link.marker = nil
                link.arrow = nil
                link.shade = nil
            end
            if not link.marker then
                local marker = Instance.new("Part")
                marker.Name = "MovingArrow_" .. link.serial
                marker.Shape = Enum.PartType.Ball
                marker.Size = Vector3.new(0.3, 0.3, 0.3)
                marker.Color = Color3.fromRGB(0, 255, 255)
                marker.Material = Enum.Material.Neon
                marker.Transparency = 0
                marker.Anchored = true
                marker.CanCollide = false
                marker.CanQuery = false
                marker.CanTouch = false
                marker.Position = link.sourceAttachment.WorldPosition
                marker.Parent = folder
                local billboard = Instance.new("BillboardGui")
                billboard.Size = UDim2.fromOffset(56, 56)
                billboard.AlwaysOnTop = true
                billboard.Adornee = marker
                billboard.Parent = marker
                local arrow = Instance.new("TextLabel")
                arrow.Size = UDim2.fromScale(1, 1)
                arrow.BackgroundTransparency = 1
                arrow.Text = "➤"
                arrow.TextColor3 = Color3.fromRGB(0, 255, 255)
                arrow.TextStrokeColor3 = Color3.new(0, 0, 0)
                arrow.TextStrokeTransparency = 0
                arrow.TextScaled = true
                arrow.Font = Enum.Font.Code
                arrow.Parent = billboard
                link.marker = marker
                link.arrow = arrow
                link.shade = nil
            end
        elseif link.marker then
            link.marker:Destroy()
            link.marker = nil
            link.arrow = nil
            link.shade = 1
            link.beam.Color = ColorSequence.new(Color3.fromRGB(0, 255, 255))
        end
        link.seen = token
    end
    for _, source in ipairs(parts) do
        local sourceData = dataByPart[source] or NS.getData(source)
        local sourceOpcode = type(sourceData) == "table" and tonumber(sourceData[1])
        if sourceData and (sourceOpcode ~= 103 or sequencerWiresEnabled) then
            local sourceState = portsByPart[source]
            local seenOutputs = {}
            for _, outputId in ipairs(NS.getOutputSignalIds(sourceData)) do
                if not seenOutputs[outputId] then
                    seenOutputs[outputId] = true
                    local outParent = sourceState and sourceState.outBySignal[outputId] or source
                    local seenTargets = {}
                    for _, target in ipairs(targetsBySignal[outputId] or EMPTY_IDS) do
                        if target ~= source and not seenTargets[target] then
                            seenTargets[target] = true
                            local targetState = portsByPart[target]
                            local inParent = targetState and targetState.inBySignal[outputId] or target
                            addLink(outParent, inParent, outputId)
                        end
                    end
                end
            end
        end
    end
    table.clear(list)
    for key, link in pairs(linksByKey) do
        if link.seen ~= token then
            NS.destroyWireLink(link)
            linksByKey[key] = nil
        else
            list[#list + 1] = link
        end
    end
    NS.wireSerial = serial
    local count = #list
    if count > 0 and not NS.wireLoopRunning then
        NS.startWireLoop()
    end
    return count
end
local commandSignalIdsCache = setmetatable({}, {__mode = "k"})local commandSignalIdsCache = setmetatable({}, {__mode = "k"})
function NS.getCommandSignalIds(data)
    if type(data) ~= "table" then
        return EMPTY_IDS
    end
    local cached = commandSignalIdsCache[data]
    if cached then
        return cached
    end
    local ids = {}
    if tonumber(data[1]) ~= 101 or type(data[2]) ~= "string" then
        commandSignalIdsCache[data] = ids
        return ids
    end
    for commandText in data[2]:gmatch("[^;]+") do
        local command, arguments = commandText:match("^%s*(%S+)%s+(.+)%s*$")
        command = command and command:lower()
        if command == "signal" then
            local signalId = arguments:match("^(%d+)")
            if signalId then
                ids[#ids + 1] = signalId
            end
        elseif command == "signalas" then
            local signalId = arguments:match("^%S+%s+(%d+)")
            if signalId then
                ids[#ids + 1] = signalId
            end
        end
    end
    commandSignalIdsCache[data] = ids
    return ids
end
local graphGui
local graphEditMode = false
local graphUndoStack = {}
local graphRedoStack = {}
-- Kept between rebuilds so Refresh (and reopening the graph) lands on the same
-- window rect and camera instead of snapping back to the default view.
-- A normal open restores the saved layout when Remember graph layout is on;
-- otherwise it starts centered at the default size.
local graphPendingState
-- The live window parts and a forward declaration so the Refresh button can
-- rebuild from module scope (and so executors can call it directly).
local graphCurrent
local refreshLogicGraph
-- Rebuild a saved graph rect inside the current viewport. The setting stores
-- plain numbers, not UDim2 objects, because the JSON encoder cannot serialize
-- Roblox datatypes. Width/height are absolute pixels; the saved position keeps
-- its scale/offset pair, then gets clamped so a smaller viewport cannot strand
-- the window off-screen.
function NS.savedGraphLayout()
    local saved = settings.graphLayout
    if type(saved) ~= "table" then
        return nil
    end
    local rawWidth, rawHeight = tonumber(saved.width), tonumber(saved.height)
    if not rawWidth or not rawHeight or rawWidth < 1 or rawHeight < 1 then
        return nil
    end
    local camera = workspace.CurrentCamera
    local viewportSize = camera and camera.ViewportSize or Vector2.new(1280, 720)
    local width = math.clamp(rawWidth, 460, math.max(460, viewportSize.X - 24))
    local height = math.clamp(rawHeight, 300, math.max(300, viewportSize.Y - 24))
    local xScale = NS.clampSettingNumber(saved.positionXScale, 0, 1, 0.5)
    local yScale = NS.clampSettingNumber(saved.positionYScale, 0, 1, 0.5)
    local centerX = xScale * viewportSize.X + NS.clampSettingNumber(saved.positionXOffset, -1000000, 1000000, 0)
    local centerY = yScale * viewportSize.Y + NS.clampSettingNumber(saved.positionYOffset, -1000000, 1000000, 0)
    centerX = math.clamp(centerX, width / 2, math.max(width / 2, viewportSize.X - width / 2))
    centerY = math.clamp(centerY, height / 2, math.max(height / 2, viewportSize.Y - height / 2))
    return {
        size = UDim2.fromOffset(width, height),
        position = UDim2.fromOffset(centerX, centerY),
        contentPosition = UDim2.fromOffset(
            NS.clampSettingNumber(saved.contentX, -1000000, 1000000, 40),
            NS.clampSettingNumber(saved.contentY, -1000000, 1000000, 40)),
        scale = NS.clampSettingNumber(saved.scale, 0.08, 8, 1),
    }
end
function NS.openLogicGraph()
    local Players = game:GetService("Players")
    local UserInputService = game:GetService("UserInputService")
    local player = Players.LocalPlayer
    local playerGui = player and player:FindFirstChildOfClass("PlayerGui")
    if not playerGui then
        return
    end
    if graphGui then
        graphGui:Destroy()
    end
    -- ACCENT lives in the editor's palette, which setupEditorTab fills in; opening the
    -- graph straight from the Visuals tab never runs that, so resolve the colour here
    -- instead of indexing a nil upvalue halfway through building the chrome.
    -- Re-derived on every open, not cached from the first one: a style change while
    -- the graph was closed used to leave the old accent on the next open.
    ACCENT = (EditorTheme and EditorTheme.Accent) or (VLib.Theme and VLib.Theme.Accent)
        or ACCENT or Color3.fromRGB(96, 150, 255)
    local editAllowed = false
    if type(NS.hasBuildAccess) == "function" then
        editAllowed = NS.hasBuildAccess()
    end
    if graphEditMode and not editAllowed then
        graphEditMode = false
    end
    local graphNodes = {}
    local parts = NS.findAllBasePartsRecursive()
    for _, part in ipairs(parts) do
        local data = NS.getData(part)
        if data then
            -- getOutputSignalIds is cached and shared: copy before the graph adds
            -- event/command ids that only it knows about.
            local outputSignalIds = table.clone(NS.getOutputSignalIds(data))
            for _, signalId in ipairs(NS.getCommandSignalIds(data)) do
                outputSignalIds[#outputSignalIds + 1] = signalId
            end
            local opcode = tonumber(data[1])
            -- GUI bricks emit signals through payload fields the shared
            -- extractor does not know about, so add them for the graph.
            if opcode == 200 and type(data[3]) == "table" then
                for _, button in ipairs(data[3]) do
                    if type(button) == "table" and button.sI ~= nil then
                        outputSignalIds[#outputSignalIds + 1] = tostring(button.sI)
                    end
                end
            end
            -- A GUI brick only belongs in the graph when one of its buttons
            -- actually sends a signal; plain surfaces and signs are skipped.
            local includeNode = opcode ~= nil
            if opcode == 200 then
                includeNode = false
                if type(data[3]) == "table" then
                    for _, button in ipairs(data[3]) do
                        if type(button) == "table" and button.sI ~= nil then
                            includeNode = true
                            break
                        end
                    end
                end
            end
            -- Every decoded block becomes a node, so the type filter lists all
            -- block kinds instead of only the ones that happen to be wired up.
            if includeNode then
                graphNodes[#graphNodes + 1] = {
                    part = part,
                    data = data,
                    outputSignalIds = outputSignalIds,
                }
            end
        end
    end
    local targetsBySignal = {}
    for index, node in ipairs(graphNodes) do
        local opcode = tonumber(node.data[1])
        if opcode ~= 106 and opcode ~= 107 then
            local seenInputs = {}
            for _, signalId in ipairs(NS.getClassIds(node.part)) do
                if not seenInputs[signalId] then
                    seenInputs[signalId] = true
                    local targets = targetsBySignal[signalId]
                    if not targets then
                        targets = {}
                        targetsBySignal[signalId] = targets
                    end
                    targets[#targets + 1] = index
                end
            end
        end
    end
    local adjacency, edgeSet = {}, {}
    for index, node in ipairs(graphNodes) do
        adjacency[index] = {}
        edgeSet[index] = {}
        local signalIds = node.outputSignalIds
        local seenSignals = {}
        for _, signalId in ipairs(signalIds) do
            if not seenSignals[signalId] then
                seenSignals[signalId] = true
                for _, targetIndex in ipairs(targetsBySignal[signalId] or EMPTY_IDS) do
                    if not edgeSet[index][targetIndex] then
                        edgeSet[index][targetIndex] = true
                        adjacency[index][#adjacency[index] + 1] = targetIndex
                    end
                end
            end
        end
    end
    -- Tarjan's algorithm groups mutually connected nodes so cycles can be placed in circles.
    local nextIndex, stack, onStack = 0, {}, {}
    local visitIndex, lowLink, components = {}, {}, {}
    local function strongConnect(nodeIndex)
        nextIndex += 1
        visitIndex[nodeIndex], lowLink[nodeIndex] = nextIndex, nextIndex
        stack[#stack + 1] = nodeIndex
        onStack[nodeIndex] = true
        for _, targetIndex in ipairs(adjacency[nodeIndex]) do
            if not visitIndex[targetIndex] then
                strongConnect(targetIndex)
                lowLink[nodeIndex] = math.min(lowLink[nodeIndex], lowLink[targetIndex])
            elseif onStack[targetIndex] then
                lowLink[nodeIndex] = math.min(lowLink[nodeIndex], visitIndex[targetIndex])
            end
        end
        if lowLink[nodeIndex] == visitIndex[nodeIndex] then
            local component = {}
            repeat
                local member = table.remove(stack)
                onStack[member] = nil
                component[#component + 1] = member
            until member == nodeIndex
            components[#components + 1] = component
        end
    end
    for index = 1, #graphNodes do
        if not visitIndex[index] then
            strongConnect(index)
        end
    end
    local componentOf, componentEdges, indegree, rank = {}, {}, {}, {}
    for componentIndex, component in ipairs(components) do
        componentEdges[componentIndex] = {}
        indegree[componentIndex] = 0
        rank[componentIndex] = 0
        for _, nodeIndex in ipairs(component) do
            componentOf[nodeIndex] = componentIndex
        end
    end
    for sourceIndex, targets in ipairs(adjacency) do
        local sourceComponent = componentOf[sourceIndex]
        for _, targetIndex in ipairs(targets) do
            local targetComponent = componentOf[targetIndex]
            if sourceComponent ~= targetComponent and not componentEdges[sourceComponent][targetComponent] then
                componentEdges[sourceComponent][targetComponent] = true
                indegree[targetComponent] += 1
            end
        end
    end
    local queue = {}
    local parentComponent, childComponents = {}, {}
    for index = 1, #components do
        childComponents[index] = {}
        if indegree[index] == 0 then
            queue[#queue + 1] = index
        end
    end
    local queueIndex = 1
    while queueIndex <= #queue do
        local sourceComponent = queue[queueIndex]
        queueIndex += 1
        for targetComponent in pairs(componentEdges[sourceComponent]) do
            rank[targetComponent] = math.max(rank[targetComponent], rank[sourceComponent] + 1)
            if not parentComponent[targetComponent] then
                parentComponent[targetComponent] = sourceComponent
                childComponents[sourceComponent][#childComponents[sourceComponent] + 1] = targetComponent
            end
            indegree[targetComponent] -= 1
            if indegree[targetComponent] == 0 then
                queue[#queue + 1] = targetComponent
            end
        end
    end
    local positions = {}
    local nodeWidth, nodeHeight = 260, 100
    local componentRadius, componentHeight, componentWidth = {}, {}, {}
    local depth, rowHeights = {}, {}
    local branchGap, rootGap, rowGap = 110, 150, 110
    local function measureComponent(componentIndex, level)
        depth[componentIndex] = level
        local count = #components[componentIndex]
        local radius = count > 1 and math.max(135, count * 46) or 0
        componentRadius[componentIndex] = radius
        componentHeight[componentIndex] = count > 1 and radius * 2 + nodeHeight or nodeHeight
        componentWidth[componentIndex] = count > 1 and radius * 2 + nodeWidth or nodeWidth
        rowHeights[level] = math.max(rowHeights[level] or 0, componentHeight[componentIndex])
        for _, childIndex in ipairs(childComponents[componentIndex]) do
            measureComponent(childIndex, level + 1)
        end
    end
    local roots = {}
    for index = 1, #components do
        if not parentComponent[index] then
            roots[#roots + 1] = index
            measureComponent(index, 0)
        end
    end
    local subtreeWidths = {}
    local function measureTree(componentIndex)
        local children = childComponents[componentIndex]
        local childrenWidth = 0
        for _, childIndex in ipairs(children) do
            childrenWidth += measureTree(childIndex) + branchGap
        end
        if #children > 0 then
            childrenWidth -= branchGap
        end
        subtreeWidths[componentIndex] = math.max(componentWidth[componentIndex], childrenWidth)
        return subtreeWidths[componentIndex]
    end
    local maxDepth, rowY = 0, {}
    for _, rootIndex in ipairs(roots) do
        measureTree(rootIndex)
    end
    for _, level in pairs(depth) do
        maxDepth = math.max(maxDepth, level)
    end
    local graphHeight, cursorY = 300, 90
    for level = 0, maxDepth do
        rowY[level] = cursorY
        cursorY += (rowHeights[level] or nodeHeight) + rowGap
    end
    graphHeight = math.max(graphHeight, cursorY + 40)
    local function placeTree(componentIndex, leftX)
        local span = subtreeWidths[componentIndex]
        local centerX = leftX + span / 2
        local centerY = rowY[depth[componentIndex]] + rowHeights[depth[componentIndex]] / 2
        local component = components[componentIndex]
        local radius = componentRadius[componentIndex]
        for memberIndex, nodeIndex in ipairs(component) do
            local angle = #component > 1 and ((memberIndex - 1) / #component) * math.pi * 2 - math.pi / 2 or 0
            positions[nodeIndex] = {
                x = centerX + math.cos(angle) * radius,
                y = centerY + math.sin(angle) * radius,
            }
        end
        local children = childComponents[componentIndex]
        local childrenWidth = 0
        for _, childIndex in ipairs(children) do
            childrenWidth += subtreeWidths[childIndex] + branchGap
        end
        if #children > 0 then
            childrenWidth -= branchGap
        end
        local childX = centerX - childrenWidth / 2
        for _, childIndex in ipairs(children) do
            placeTree(childIndex, childX)
            childX += subtreeWidths[childIndex] + branchGap
        end
    end
    local totalRootWidth = 0
    for _, rootIndex in ipairs(roots) do
        totalRootWidth += subtreeWidths[rootIndex] + rootGap
    end
    if #roots > 0 then
        totalRootWidth -= rootGap
    end
    local graphWidth = math.max(300, totalRootWidth + 300)
    local rootX = 150
    for _, rootIndex in ipairs(roots) do
        placeTree(rootIndex, rootX)
        rootX += subtreeWidths[rootIndex] + rootGap
    end
    local screen = Instance.new("ScreenGui")
    screen.Name = "MAS_LogicGraph"
    screen.ResetOnSpawn = false
    screen.DisplayOrder = 20
    screen.Parent = playerGui
    graphGui = screen
    local background = Instance.new("Frame")
    -- content and scale are declared here so handlers built before the canvas
    -- (the graph JSON import button) capture them instead of a nil global.
    local content, scale
    background.Name = "GraphWindow"
    background.AnchorPoint = Vector2.new(0.5, 0.5)
    -- A Refresh passes its live rect through graphPendingState; a normal open
    -- prefers the saved rect so window size/pan/zoom survive executor sessions.
    local pendingCamera = graphPendingState ~= nil
    local layout = graphPendingState
    graphPendingState = nil
    if not layout and settings.graphRememberLayout then
        layout = NS.savedGraphLayout()
    end
    background.Position = (layout and layout.position) or UDim2.fromScale(0.5, 0.5)
    background.Size = (layout and layout.size) or UDim2.new(0.9, 0, 0.85, 0)
    background.BackgroundColor3 = Color3.fromRGB(18, 22, 32)
    background.BackgroundTransparency = settings.graphBackgroundTransparency
    background.BorderSizePixel = 0
    background.Parent = screen
    local header = Instance.new("Frame")
    header.Size = UDim2.new(1, 0, 0, 44)
    header.BackgroundColor3 = Color3.fromRGB(30, 36, 50)
    header.Active = true
    header.Parent = background
    local toolbar = Instance.new("Frame")
    toolbar.Name = "GraphToolbar"
    toolbar.Position = UDim2.fromOffset(0, 44)
    toolbar.Size = UDim2.new(1, 0, 0, 38)
    toolbar.BackgroundColor3 = Color3.fromRGB(22, 27, 39)
    toolbar.BorderSizePixel = 0
    toolbar.Parent = background
    local toolbarLine = Instance.new("Frame")
    toolbarLine.Size = UDim2.new(1, 0, 0, 1)
    toolbarLine.Position = UDim2.new(0, 0, 1, -1)
    toolbarLine.BackgroundColor3 = Color3.fromRGB(45, 55, 75)
    toolbarLine.BorderSizePixel = 0
    toolbarLine.Parent = toolbar
    local buttonStrip = Instance.new("ScrollingFrame")
    buttonStrip.Name = "GraphToolbarButtons"
    buttonStrip.Position = UDim2.fromOffset(6, 0)
    buttonStrip.Size = UDim2.new(1, -212, 1, 0)
    buttonStrip.BackgroundTransparency = 1
    buttonStrip.BorderSizePixel = 0
    buttonStrip.ScrollBarThickness = 3
    buttonStrip.ScrollBarImageColor3 = Color3.fromRGB(90, 105, 130)
    buttonStrip.ScrollingDirection = Enum.ScrollingDirection.X
    buttonStrip.AutomaticCanvasSize = Enum.AutomaticSize.X
    buttonStrip.CanvasSize = UDim2.fromOffset(0, 0)
    buttonStrip.Parent = toolbar
    local stripLayout = Instance.new("UIListLayout")
    stripLayout.FillDirection = Enum.FillDirection.Horizontal
    stripLayout.VerticalAlignment = Enum.VerticalAlignment.Center
    stripLayout.SortOrder = Enum.SortOrder.LayoutOrder
    stripLayout.Padding = UDim.new(0, 6)
    stripLayout.Parent = buttonStrip
    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, -100, 1, 0)
    title.Position = UDim2.fromOffset(12, 0)
    title.BackgroundTransparency = 1
    title.TextColor3 = Color3.new(1, 1, 1)
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.TextTruncate = Enum.TextTruncate.AtEnd
    title.Font = Enum.Font.Code
    title.TextSize = 18
    title.Text = ("Logic graph • %d nodes • scroll to zoom, drag to pan, zoom buttons, corner to resize"):format(#graphNodes)
    title.Parent = header
    local baseTitle = title.Text
    -- Windows caption-style close: flat until hovered, then the red bar with
    -- a white X, filling the header height.
    local close = Instance.new("TextButton")
    close.Size = UDim2.fromOffset(46, 44)
    close.Position = UDim2.new(1, -46, 0, 0)
    close.BackgroundColor3 = Color3.fromRGB(232, 17, 35)
    close.BackgroundTransparency = 1
    close.BorderSizePixel = 0
    close.AutoButtonColor = false
    close.Text = ""
    close.Parent = header
    -- Draw the X with two bars: the glyph is far too small at any text size.
    local closeBars = {}
    for _, rotation in ipairs({45, -45}) do
        local bar = Instance.new("Frame")
        bar.Size = UDim2.fromOffset(26, 2)
        bar.AnchorPoint = Vector2.new(0.5, 0.5)
        bar.Position = UDim2.fromScale(0.5, 0.5)
        bar.Rotation = rotation
        bar.BackgroundColor3 = Color3.fromRGB(235, 238, 245)
        bar.BorderSizePixel = 0
        bar.Parent = close
        closeBars[#closeBars + 1] = bar
    end
    local function tintClose(color)
        for _, bar in ipairs(closeBars) do
            bar.BackgroundColor3 = color
        end
    end
    close.MouseEnter:Connect(function()
        close.BackgroundTransparency = 0
        tintClose(Color3.new(1, 1, 1))
    end)
    close.MouseLeave:Connect(function()
        close.BackgroundTransparency = 1
        tintClose(Color3.fromRGB(235, 238, 245))
    end)
    close.Activated:Connect(function()
        screen:Destroy()
    end)
    -- Chrome-style refresh as a matching caption button, left of Close.
    local refresh = Instance.new("TextButton")
    refresh.Size = UDim2.fromOffset(42, 44)
    refresh.Position = UDim2.new(1, -88, 0, 0)
    refresh.BackgroundColor3 = Color3.new(1, 1, 1)
    refresh.BackgroundTransparency = 1
    refresh.BorderSizePixel = 0
    refresh.Text = ""
    refresh.AutoButtonColor = false
    refresh.Parent = header
    local refreshIcon = Instance.new("ImageLabel")
    refreshIcon.Size = UDim2.fromOffset(19, 19)
    refreshIcon.Position = UDim2.fromScale(0.5, 0.5)
    refreshIcon.AnchorPoint = Vector2.new(0.5, 0.5)
    refreshIcon.BackgroundTransparency = 1
    refreshIcon.Image = "rbxassetid://10734933222"
    refreshIcon.ImageColor3 = Color3.fromRGB(225, 233, 250)
    refreshIcon.Parent = refresh
    refresh.MouseEnter:Connect(function()
        refresh.BackgroundTransparency = 0.9
        refreshIcon.ImageColor3 = Color3.new(1, 1, 1)
    end)
    refresh.MouseLeave:Connect(function()
        refresh.BackgroundTransparency = 1
        refreshIcon.ImageColor3 = Color3.fromRGB(225, 233, 250)
    end)
    -- Caption-style minimize button, left of Refresh.
    local minimizeButton = Instance.new("TextButton")
    minimizeButton.Size = UDim2.fromOffset(42, 44)
    minimizeButton.Position = UDim2.new(1, -130, 0, 0)
    minimizeButton.BackgroundColor3 = Color3.new(1, 1, 1)
    minimizeButton.BackgroundTransparency = 1
    minimizeButton.BorderSizePixel = 0
    minimizeButton.Text = "—"
    minimizeButton.TextColor3 = Color3.fromRGB(225, 233, 250)
    minimizeButton.Font = Enum.Font.GothamBold
    minimizeButton.TextSize = 22
    minimizeButton.AutoButtonColor = false
    minimizeButton.Parent = header
    minimizeButton.MouseEnter:Connect(function()
        minimizeButton.BackgroundTransparency = 0.9
        minimizeButton.TextColor3 = Color3.new(1, 1, 1)
    end)
    minimizeButton.MouseLeave:Connect(function()
        minimizeButton.BackgroundTransparency = 1
        minimizeButton.TextColor3 = Color3.fromRGB(225, 233, 250)
    end)
    -- Node filters: block type plus a live "contains" text filter.
    local kindNames = {}
    local kindCounts = {}
    local graphNodeEntries = {}
    local graphWireFrames = {}
    local graphFiltering = false
    -- Global setting and an active search filter both decide wire visibility;
    -- keeping this in one place makes the Settings toggle work on an open graph.
    local function updateGraphWireVisibility()
        for _, wire in ipairs(graphWireFrames) do
            wire.Visible = settings.graphShowWires and not graphFiltering
        end
    end
    local selectedKinds = {}
    local applyGraphFilter
    local syncTypeButton
    local typeMenu, typeCatcher
    local closeVacantPanel
    local function closeTypeMenu()
        if typeCatcher then
            typeCatcher:Destroy()
            typeCatcher = nil
        end
        if typeMenu then
            typeMenu:Destroy()
            typeMenu = nil
        end
    end
    local searchHolder = Instance.new("Frame")
    searchHolder.Size = UDim2.fromOffset(190, 28)
    searchHolder.AnchorPoint = Vector2.new(1, 0.5)
    searchHolder.Position = UDim2.new(1, -8, 0.5, 0)
    searchHolder.BackgroundColor3 = Color3.new(
        ACCENT.R * 0.16 + 0.03, ACCENT.G * 0.16 + 0.03, ACCENT.B * 0.16 + 0.035)
    searchHolder.BorderSizePixel = 0
    searchHolder.ZIndex = 2
    searchHolder.Parent = toolbar
    local searchCorner = Instance.new("UICorner")
    searchCorner.CornerRadius = UDim.new(0, 6)
    searchCorner.Parent = searchHolder
    local searchStroke = Instance.new("UIStroke")
    searchStroke.Color = Color3.fromRGB(70, 82, 105)
    searchStroke.Thickness = 1
    searchStroke.Transparency = 0.1
    searchStroke.Parent = searchHolder
    local searchBox = Instance.new("TextBox")
    searchBox.Name = "NodeSearch"
    searchBox.Size = UDim2.new(1, -46, 1, 0)
    searchBox.Position = UDim2.fromOffset(10, 0)
    searchBox.BackgroundTransparency = 1
    searchBox.Text = ""
    searchBox.PlaceholderText = "Search…"
    searchBox.PlaceholderColor3 = Color3.fromRGB(118, 130, 152)
    searchBox.TextColor3 = Color3.fromRGB(228, 235, 248)
    searchBox.TextSize = 14
    searchBox.Font = Enum.Font.Gotham
    searchBox.TextXAlignment = Enum.TextXAlignment.Left
    searchBox.ClearTextOnFocus = false
    searchBox.ZIndex = 3
    searchBox.Parent = searchHolder
    -- The syntax help lives behind a [?] button, so the placeholder stays short
    -- and the box can never overflow into the refresh button.
    local helpPopup, helpCatcher
    local function closeHelp()
        if helpCatcher then
            helpCatcher:Destroy()
            helpCatcher = nil
        end
        if helpPopup then
            helpPopup:Destroy()
            helpPopup = nil
        end
    end
    local helpButton = Instance.new("TextButton")
    helpButton.Name = "SearchHelp"
    helpButton.Size = UDim2.fromOffset(18, 18)
    helpButton.Position = UDim2.new(1, -22, 0.5, -9)
    -- Derived from the accent lane so a UI style recolours the search chrome.
    helpButton.BackgroundColor3 = Color3.new(
        ACCENT.R * 0.32 + 0.02, ACCENT.G * 0.32 + 0.02, ACCENT.B * 0.32 + 0.03)
    helpButton.BorderSizePixel = 0
    helpButton.Text = "?"
    helpButton.TextColor3 = Color3.new(
        ACCENT.R * 0.5 + 0.5, ACCENT.G * 0.5 + 0.5, ACCENT.B * 0.5 + 0.5)
    helpButton.Font = Enum.Font.GothamBold
    helpButton.TextSize = 12
    helpButton.AutoButtonColor = false
    helpButton.ZIndex = 3
    helpButton.Parent = searchHolder
    local helpCorner = Instance.new("UICorner")
    helpCorner.CornerRadius = UDim.new(1, 0)
    helpCorner.Parent = helpButton
    helpButton.MouseEnter:Connect(function()
        helpButton.BackgroundColor3 = Color3.new(
            ACCENT.R * 0.42 + 0.03, ACCENT.G * 0.42 + 0.03, ACCENT.B * 0.42 + 0.04)
    end)
    helpButton.MouseLeave:Connect(function()
        helpButton.BackgroundColor3 = Color3.new(
            ACCENT.R * 0.32 + 0.02, ACCENT.G * 0.32 + 0.02, ACCENT.B * 0.32 + 0.03)
    end)
    local function openHelp()
        closeHelp()
        if closeVacantPanel then
            closeVacantPanel()
        end
        helpCatcher = Instance.new("TextButton")
        helpCatcher.Name = "SearchHelpCatcher"
        helpCatcher.Size = UDim2.fromScale(1, 1)
        helpCatcher.BackgroundTransparency = 1
        helpCatcher.Text = ""
        helpCatcher.AutoButtonColor = false
        helpCatcher.ZIndex = 58
        helpCatcher.Parent = screen
        helpCatcher.Activated:Connect(closeHelp)
        helpPopup = Instance.new("Frame")
        helpPopup.Name = "SearchHelpPopup"
        helpPopup.AnchorPoint = Vector2.new(1, 0)
        helpPopup.Position = UDim2.new(1, -16, 0, 88)
        helpPopup.Size = UDim2.fromOffset(340, 142)
        helpPopup.BackgroundColor3 = Color3.fromRGB(24, 29, 41)
        helpPopup.BorderSizePixel = 0
        helpPopup.ZIndex = 60
        helpPopup.Parent = background
        local popupCorner = Instance.new("UICorner")
        popupCorner.CornerRadius = UDim.new(0, 8)
        popupCorner.Parent = helpPopup
        local popupStroke = Instance.new("UIStroke")
        popupStroke.Color = Color3.fromRGB(70, 82, 105)
        popupStroke.Thickness = 1
        popupStroke.Transparency = 0.15
        popupStroke.Parent = helpPopup
        local titleLabel = Instance.new("TextLabel")
        titleLabel.Size = UDim2.new(1, -24, 0, 18)
        titleLabel.Position = UDim2.fromOffset(12, 10)
        titleLabel.BackgroundTransparency = 1
        titleLabel.Text = "Search help"
        titleLabel.TextColor3 = Color3.fromRGB(235, 240, 250)
        titleLabel.Font = Enum.Font.GothamBold
        titleLabel.TextSize = 13
        titleLabel.TextXAlignment = Enum.TextXAlignment.Left
        titleLabel.ZIndex = 61
        titleLabel.Parent = helpPopup
        local body = Instance.new("TextLabel")
        body.Size = UDim2.new(1, -24, 1, -38)
        body.Position = UDim2.fromOffset(12, 30)
        body.BackgroundTransparency = 1
        body.Text = table.concat({
            '<font color="#68DDF5">text</font>  matches a block kind and its payload.',
            '<font color="#68DDF5">signal:9201,9203</font>  blocks that send or receive those ids.',
            '<font color="#68DDF5">signal:9201 luck</font>  ids plus payload text.',
            '<font color="#68DDF5">All types</font>  tick several kinds; All types clears.',
        }, "\n\n")
        body.TextColor3 = Color3.fromRGB(198, 208, 226)
        body.Font = Enum.Font.Gotham
        body.TextSize = 12
        body.TextXAlignment = Enum.TextXAlignment.Left
        body.TextYAlignment = Enum.TextYAlignment.Top
        body.TextWrapped = true
        body.RichText = true
        body.ZIndex = 61
        body.Parent = helpPopup
    end
    helpButton.Activated:Connect(function()
        if helpPopup then
            closeHelp()
        else
            openHelp()
        end
    end)
    -- Block-type filter with a small menu; "All types" clears it.
    local typeButton = Instance.new("TextButton")
    typeButton.Name = "TypeFilter"
    typeButton.Size = UDim2.fromOffset(116, 28)
    typeButton.LayoutOrder = 6
    typeButton.BackgroundColor3 = Color3.new(
        ACCENT.R * 0.16 + 0.03, ACCENT.G * 0.16 + 0.03, ACCENT.B * 0.16 + 0.035)
    typeButton.BorderSizePixel = 0
    typeButton.Text = "All types"
    typeButton.TextColor3 = Color3.fromRGB(200, 210, 230)
    typeButton.Font = Enum.Font.Gotham
    typeButton.TextSize = 14
    typeButton.TextTruncate = Enum.TextTruncate.AtEnd
    typeButton.AutoButtonColor = false
    typeButton.ZIndex = 2
    typeButton.Parent = buttonStrip
    local typeCorner = Instance.new("UICorner")
    typeCorner.CornerRadius = UDim.new(0, 6)
    typeCorner.Parent = typeButton
    local typeStroke = Instance.new("UIStroke")
    typeStroke.Color = Color3.fromRGB(70, 82, 105)
    typeStroke.Thickness = 1
    typeStroke.Transparency = 0.1
    typeStroke.Parent = typeButton
    syncTypeButton = function()
        local selected, onlyKind = 0, nil
        for kind in pairs(selectedKinds) do
            selected = selected + 1
            onlyKind = kind
        end
        if selected == 0 then
            typeButton.Text = "All types"
            typeButton.TextColor3 = Color3.fromRGB(200, 210, 230)
        elseif selected == 1 then
            typeButton.Text = #onlyKind > 14 and (onlyKind:sub(1, 13) .. "…") or onlyKind
            typeButton.TextColor3 = Color3.new(1, 1, 1)
        else
            typeButton.Text = ("%d types"):format(selected)
            typeButton.TextColor3 = Color3.new(1, 1, 1)
        end
    end
    local function openTypeMenu()
        closeTypeMenu()
        if closeVacantPanel then
            closeVacantPanel()
        end
        local rows = #kindNames + 1
        local menuHeight = math.min(rows, 10) * 30 + 8
        local catcher = Instance.new("TextButton")
        catcher.Name = "TypeMenuCatcher"
        catcher.Size = UDim2.fromScale(1, 1)
        catcher.BackgroundTransparency = 1
        catcher.Text = ""
        catcher.ZIndex = 38
        catcher.AutoButtonColor = false
        catcher.Parent = screen
        catcher.Activated:Connect(closeTypeMenu)
        typeCatcher = catcher
        local menu = Instance.new("ScrollingFrame")
        menu.Name = "TypeFilterMenu"
        menu.Position = UDim2.new(0, 6, 1, 4)
        menu.Size = UDim2.fromOffset(198, menuHeight)
        menu.BackgroundColor3 = Color3.fromRGB(16, 20, 29)
        menu.BackgroundTransparency = 0.02
        menu.BorderSizePixel = 0
        menu.ScrollBarThickness = 5
        menu.ScrollBarImageColor3 = Color3.fromRGB(90, 105, 130)
        menu.CanvasSize = UDim2.fromOffset(0, rows * 30 + 8)
        menu.ZIndex = 39
        menu.Parent = toolbar
        typeMenu = menu
        local menuCorner = Instance.new("UICorner")
        menuCorner.CornerRadius = UDim.new(0, 6)
        menuCorner.Parent = menu
        local menuStroke = Instance.new("UIStroke")
        menuStroke.Color = Color3.fromRGB(70, 82, 105)
        menuStroke.Thickness = 1
        menuStroke.Transparency = 0.05
        menuStroke.Parent = menu
        local padding = Instance.new("UIPadding")
        padding.PaddingLeft = UDim.new(0, 4)
        padding.PaddingRight = UDim.new(0, 4)
        padding.PaddingTop = UDim.new(0, 4)
        padding.Parent = menu
        local rowGroup = Instance.new("Frame")
        rowGroup.Name = "TypeRows"
        rowGroup.Size = UDim2.fromScale(1, 1)
        rowGroup.BackgroundTransparency = 1
        rowGroup.Parent = menu
        local function refreshRows()
            for _, child in ipairs(rowGroup:GetChildren()) do
                child:Destroy()
            end
            local anySelected = next(selectedKinds) ~= nil
            local function addRow(rowIndex, label, kind)
                local ticked = kind == nil and not anySelected or (kind ~= nil and selectedKinds[kind] == true)
                local baseColor = ticked and Color3.fromRGB(46, 60, 84) or Color3.fromRGB(24, 29, 40)
                local row = Instance.new("TextButton")
                row.Size = UDim2.new(1, -8, 0, 28)
                row.Position = UDim2.fromOffset(0, (rowIndex - 1) * 30)
                row.BackgroundColor3 = baseColor
                row.BorderSizePixel = 0
                row.Text = ""
                row.AutoButtonColor = false
                row.ZIndex = 40
                row.Parent = rowGroup
                local box = Instance.new("Frame")
                box.Size = UDim2.fromOffset(14, 14)
                box.Position = UDim2.fromOffset(6, 7)
                box.BackgroundColor3 = ticked and Color3.fromRGB(82, 146, 255) or Color3.fromRGB(15, 19, 27)
                box.BorderSizePixel = 0
                box.ZIndex = 41
                box.Parent = row
                local boxCorner = Instance.new("UICorner")
                boxCorner.CornerRadius = UDim.new(0, 3)
                boxCorner.Parent = box
                local boxStroke = Instance.new("UIStroke")
                boxStroke.Color = ticked and Color3.fromRGB(150, 190, 255) or Color3.fromRGB(92, 106, 132)
                boxStroke.Thickness = 1
                boxStroke.Parent = box
                if ticked then
                    local shortBar = Instance.new("Frame")
                    shortBar.Size = UDim2.fromOffset(5, 2)
                    shortBar.AnchorPoint = Vector2.new(0.5, 0.5)
                    shortBar.Position = UDim2.fromScale(0.34, 0.6)
                    shortBar.Rotation = 45
                    shortBar.BackgroundColor3 = Color3.new(1, 1, 1)
                    shortBar.BorderSizePixel = 0
                    shortBar.ZIndex = 42
                    shortBar.Parent = box
                    local longBar = Instance.new("Frame")
                    longBar.Size = UDim2.fromOffset(8, 2)
                    longBar.AnchorPoint = Vector2.new(0.5, 0.5)
                    longBar.Position = UDim2.fromScale(0.62, 0.46)
                    longBar.Rotation = -45
                    longBar.BackgroundColor3 = Color3.new(1, 1, 1)
                    longBar.BorderSizePixel = 0
                    longBar.ZIndex = 42
                    longBar.Parent = box
                end
                local text = Instance.new("TextLabel")
                text.Size = UDim2.new(1, -30, 1, 0)
                text.Position = UDim2.fromOffset(26, 0)
                text.BackgroundTransparency = 1
                text.Text = label
                text.TextXAlignment = Enum.TextXAlignment.Left
                text.TextColor3 = ticked and Color3.new(1, 1, 1) or Color3.fromRGB(215, 224, 240)
                text.Font = Enum.Font.Gotham
                text.TextSize = 14
                text.TextTruncate = Enum.TextTruncate.AtEnd
                text.ZIndex = 41
                text.Parent = row
                row.MouseEnter:Connect(function()
                    row.BackgroundColor3 = Color3.fromRGB(42, 52, 72)
                end)
                row.MouseLeave:Connect(function()
                    row.BackgroundColor3 = baseColor
                end)
                row.Activated:Connect(function()
                    if kind == nil then
                        selectedKinds = {}
                    elseif selectedKinds[kind] then
                        selectedKinds[kind] = nil
                    else
                        selectedKinds[kind] = true
                    end
                    syncTypeButton()
                    refreshRows()
                    if applyGraphFilter then
                        applyGraphFilter()
                    end
                end)
            end
            addRow(1, ("All types  (%d)"):format(#graphNodeEntries), nil)
            for optionIndex, kind in ipairs(kindNames) do
                addRow(optionIndex + 1, ("%s  (%d)"):format(kind, kindCounts[kind] or 0), kind)
            end
        end
        refreshRows()
    end
    typeButton.Activated:Connect(function()
        if typeMenu then
            closeTypeMenu()
        else
            openTypeMenu()
        end
    end)
    if type(masInterpreter) == "table" then
        masInterpreter.openGraphFilters = openTypeMenu
    end
    typeButton.MouseEnter:Connect(function()
        typeButton.BackgroundColor3 = Color3.new(
            ACCENT.R * 0.26 + 0.05, ACCENT.G * 0.26 + 0.05, ACCENT.B * 0.26 + 0.06)
    end)
    typeButton.MouseLeave:Connect(function()
        typeButton.BackgroundColor3 = Color3.new(
            ACCENT.R * 0.16 + 0.03, ACCENT.G * 0.16 + 0.03, ACCENT.B * 0.16 + 0.035)
    end)
    -- Vacant ClassId sub-window: lists free whole numbers in 1-9999 as
    -- intervals. The same occupied set decides the fire node's temporary id.
    local vacantPanel, vacantBody, vacantCount
    local vacantBaseColor = Color3.new(
        ACCENT.R * 0.16 + 0.03, ACCENT.G * 0.16 + 0.03, ACCENT.B * 0.16 + 0.035)
    local vacantHoverColor = Color3.new(
        ACCENT.R * 0.26 + 0.05, ACCENT.G * 0.26 + 0.05, ACCENT.B * 0.26 + 0.06)
    local vacantActiveColor = Color3.fromRGB(46, 60, 84)
    local vacantButton = Instance.new("TextButton")
    vacantButton.Name = "VacantClassIdsButton"
    vacantButton.Size = UDim2.fromOffset(120, 28)
    vacantButton.LayoutOrder = 1
    vacantButton.BackgroundColor3 = vacantBaseColor
    vacantButton.BorderSizePixel = 0
    vacantButton.Text = "Vacant IDs"
    vacantButton.TextColor3 = Color3.fromRGB(200, 210, 230)
    vacantButton.Font = Enum.Font.Gotham
    vacantButton.TextSize = 14
    vacantButton.TextTruncate = Enum.TextTruncate.AtEnd
    vacantButton.AutoButtonColor = false
    vacantButton.ZIndex = 2
    vacantButton.Parent = buttonStrip
    local vacantCorner = Instance.new("UICorner")
    vacantCorner.CornerRadius = UDim.new(0, 6)
    vacantCorner.Parent = vacantButton
    local vacantStroke = Instance.new("UIStroke")
    vacantStroke.Color = Color3.fromRGB(70, 82, 105)
    vacantStroke.Thickness = 1
    vacantStroke.Transparency = 0.1
    vacantStroke.Parent = vacantButton
    vacantButton.MouseEnter:Connect(function()
        if not vacantPanel then
            vacantButton.BackgroundColor3 = vacantHoverColor
        end
    end)
    vacantButton.MouseLeave:Connect(function()
        if not vacantPanel then
            vacantButton.BackgroundColor3 = vacantBaseColor
        end
    end)
    closeVacantPanel = function()
        if vacantPanel then
            vacantPanel:Destroy()
            vacantPanel = nil
        end
        vacantBody = nil
        vacantCount = nil
        vacantButton.BackgroundColor3 = vacantBaseColor
        vacantButton.TextColor3 = Color3.fromRGB(200, 210, 230)
    end
    local function vacantIdSummary()
        local used = NS.collectOccupiedClassIds(parts, graphNodes)
        local intervals = NS.vacantClassIdIntervals(used, 1, 9999)
        local total = 0
        for _, span in ipairs(intervals) do
            total = total + (span[2] - span[1] + 1)
        end
        return intervals, NS.formatClassIdIntervals(intervals), total
    end
    local function openVacantPanel()
        closeVacantPanel()
        closeHelp()
        closeTypeMenu()
        local _, intervalText, total = vacantIdSummary()
        vacantButton.BackgroundColor3 = vacantActiveColor
        vacantButton.TextColor3 = Color3.new(1, 1, 1)
        vacantPanel = Instance.new("Frame")
        vacantPanel.Name = "VacantClassIdsWindow"
        vacantPanel.AnchorPoint = Vector2.new(1, 0)
        vacantPanel.Position = UDim2.new(1, -16, 0, 88)
        vacantPanel.Size = UDim2.fromOffset(330, 252)
        vacantPanel.BackgroundColor3 = Color3.fromRGB(24, 29, 41)
        vacantPanel.BackgroundTransparency = 0.02
        vacantPanel.BorderSizePixel = 0
        vacantPanel.ZIndex = 55
        vacantPanel.Parent = background
        local panelCorner = Instance.new("UICorner")
        panelCorner.CornerRadius = UDim.new(0, 8)
        panelCorner.Parent = vacantPanel
        local panelStroke = Instance.new("UIStroke")
        panelStroke.Color = Color3.fromRGB(70, 82, 105)
        panelStroke.Thickness = 1
        panelStroke.Transparency = 0.1
        panelStroke.Parent = vacantPanel
        local panelTitle = Instance.new("TextLabel")
        panelTitle.Size = UDim2.new(1, -46, 0, 20)
        panelTitle.Position = UDim2.fromOffset(14, 10)
        panelTitle.BackgroundTransparency = 1
        panelTitle.Text = "Vacant Class IDs (1-9999)"
        panelTitle.TextColor3 = Color3.fromRGB(235, 240, 250)
        panelTitle.Font = Enum.Font.GothamBold
        panelTitle.TextSize = 13
        panelTitle.TextXAlignment = Enum.TextXAlignment.Left
        panelTitle.ZIndex = 56
        panelTitle.Parent = vacantPanel
        local panelClose = Instance.new("TextButton")
        panelClose.Name = "VacantClose"
        panelClose.Size = UDim2.fromOffset(24, 22)
        panelClose.Position = UDim2.new(1, -30, 0, 6)
        panelClose.BackgroundColor3 = Color3.fromRGB(34, 42, 58)
        panelClose.BorderSizePixel = 0
        panelClose.Text = "×"
        panelClose.TextColor3 = Color3.fromRGB(220, 228, 242)
        panelClose.Font = Enum.Font.GothamBold
        panelClose.TextSize = 14
        panelClose.AutoButtonColor = false
        panelClose.ZIndex = 57
        panelClose.Parent = vacantPanel
        local closeCorner = Instance.new("UICorner")
        closeCorner.CornerRadius = UDim.new(0, 4)
        closeCorner.Parent = panelClose
        panelClose.Activated:Connect(closeVacantPanel)
        local info = Instance.new("TextLabel")
        info.Size = UDim2.new(1, -28, 0, 16)
        info.Position = UDim2.fromOffset(14, 32)
        info.BackgroundTransparency = 1
        info.Text = "Not used by a ClassId or output signal."
        info.TextColor3 = Color3.fromRGB(150, 166, 190)
        info.Font = Enum.Font.Gotham
        info.TextSize = 11
        info.TextXAlignment = Enum.TextXAlignment.Left
        info.TextTruncate = Enum.TextTruncate.AtEnd
        info.ZIndex = 56
        info.Parent = vacantPanel
        vacantCount = Instance.new("TextLabel")
        vacantCount.Name = "VacantCount"
        vacantCount.Size = UDim2.new(1, -28, 0, 16)
        vacantCount.Position = UDim2.fromOffset(14, 49)
        vacantCount.BackgroundTransparency = 1
        vacantCount.Text = ("%d of 9999 ids are vacant."):format(total)
        vacantCount.TextColor3 = Color3.fromRGB(160, 255, 190)
        vacantCount.Font = Enum.Font.Gotham
        vacantCount.TextSize = 11
        vacantCount.TextXAlignment = Enum.TextXAlignment.Left
        vacantCount.ZIndex = 56
        vacantCount.Parent = vacantPanel
        local scroll = Instance.new("ScrollingFrame")
        scroll.Name = "VacantScroll"
        scroll.Position = UDim2.fromOffset(10, 70)
        scroll.Size = UDim2.new(1, -20, 1, -80)
        scroll.BackgroundColor3 = Color3.fromRGB(16, 20, 29)
        scroll.BorderSizePixel = 0
        scroll.ScrollBarThickness = 5
        scroll.ScrollBarImageColor3 = Color3.fromRGB(90, 105, 130)
        scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
        scroll.CanvasSize = UDim2.fromOffset(0, 0)
        scroll.ZIndex = 56
        scroll.Parent = vacantPanel
        local scrollCorner = Instance.new("UICorner")
        scrollCorner.CornerRadius = UDim.new(0, 5)
        scrollCorner.Parent = scroll
        vacantBody = Instance.new("TextLabel")
        vacantBody.Name = "VacantBody"
        vacantBody.Position = UDim2.fromOffset(8, 8)
        vacantBody.Size = UDim2.new(1, -16, 0, 0)
        vacantBody.AutomaticSize = Enum.AutomaticSize.Y
        vacantBody.BackgroundTransparency = 1
        vacantBody.Font = Enum.Font.Code
        vacantBody.TextSize = 14
        vacantBody.TextColor3 = Color3.fromRGB(198, 224, 255)
        vacantBody.TextXAlignment = Enum.TextXAlignment.Left
        vacantBody.TextYAlignment = Enum.TextYAlignment.Top
        vacantBody.TextWrapped = true
        vacantBody.Text = intervalText ~= "" and intervalText or "No vacant ids in 1-9999."
        vacantBody.ZIndex = 57
        vacantBody.Parent = scroll
    end
    vacantButton.Activated:Connect(function()
        if vacantPanel then
            closeVacantPanel()
        else
            openVacantPanel()
        end
    end)
    -- Luau export: converts every node and signal id to one script, saves it
    -- as MAS_Code/LogicGraph.luau, and shows the source with a Copy button.
    local luauPanel, luauSource = nil, nil
    local luauButton = Instance.new("TextButton")
    luauButton.Name = "ConvertToLuauButton"
    luauButton.Size = UDim2.fromOffset(96, 28)
    luauButton.LayoutOrder = 2
    luauButton.BackgroundColor3 = vacantBaseColor
    luauButton.BorderSizePixel = 0
    luauButton.Text = "→ Luau"
    luauButton.TextColor3 = Color3.fromRGB(200, 210, 230)
    luauButton.Font = Enum.Font.Gotham
    luauButton.TextSize = 14
    luauButton.AutoButtonColor = false
    luauButton.ZIndex = 2
    luauButton.Parent = buttonStrip
    local luauCorner = Instance.new("UICorner")
    luauCorner.CornerRadius = UDim.new(0, 6)
    luauCorner.Parent = luauButton
    local luauStroke = Instance.new("UIStroke")
    luauStroke.Color = Color3.fromRGB(70, 82, 105)
    luauStroke.Thickness = 1
    luauStroke.Transparency = 0.1
    luauStroke.Parent = luauButton
    luauButton.MouseEnter:Connect(function()
        luauButton.BackgroundColor3 = vacantHoverColor
    end)
    luauButton.MouseLeave:Connect(function()
        luauButton.BackgroundColor3 = vacantBaseColor
    end)
    -- Logic graph JSON: a compact snapshot of the open graph that can be imported
    -- back into a build through the model/import flow. Nodes keep their current
    -- decoded data and the graph rebuilds its signal ids from that data on import.
    local GRAPH_FOLDER = "MAS_Models"
    local graphJsonPanel, graphJsonSource = nil, nil
    local function graphNodeSnapshot(node)
        local part = node.part
        local path, partName
        if typeof(part) == "Instance" then
            local okPath, fullName = pcall(function()
                return part:GetFullName()
            end)
            if okPath and type(fullName) == "string" and fullName ~= "" then
                path = fullName
            end
            partName = part.Name
        end
        return {
            part = path,
            name = partName,
            data = node.data,
            inputSignalIds = NS.getClassIds(part),
            outputSignalIds = node.outputSignalIds,
        }
    end
    local function graphSnapshotToJson()
        if type(graphNodes) ~= "table" then
            return nil
        end
        local snapshot = {}
        for index = 1, #graphNodes do
            snapshot[index] = graphNodeSnapshot(graphNodes[index])
        end
        local ok, json = pcall(function()
            return HttpService:JSONEncode(snapshot)
        end)
        if not ok or type(json) ~= "string" then
            return nil
        end
        return json
    end
    local function graphJsonToNodes(json)
        local decodeOk, snapshot = pcall(function()
            return HttpService:JSONDecode(json)
        end)
        if not decodeOk or type(snapshot) ~= "table" then
            return nil, "JSON is not a valid graph snapshot"
        end
        local nodes = {}
        for index = 1, #snapshot do
            local entry = snapshot[index]
            if type(entry) ~= "table" then
                return nil, "snapshot entry " .. index .. " is not a table"
            end
            local partOk = type(entry.part) == "string" and entry.part ~= ""
            local dataOk = type(entry.data) == "table"
            if not partOk or not dataOk then
                return nil, "snapshot entry " .. index .. " is missing part/data"
            end
            local ids = entry.outputSignalIds
            if type(ids) ~= "table" then
                ids = EMPTY_IDS
            end
            local inputs = entry.inputSignalIds
            if type(inputs) ~= "table" then
                inputs = nil
            end
            nodes[#nodes + 1] = {
                part = entry.part,
                data = entry.data,
                outputSignalIds = ids,
                inputSignalIds = inputs,
            }
        end
        return nodes, nil
    end
    -- The snapshot stores a part as its full name string, because JSON cannot
    -- carry an Instance. On import, find the workspace part with that name.
    local function graphFindPartByPath(path)
        if type(path) ~= "string" or path == "" then
            return nil
        end
        local okWalk, found = pcall(function()
            local node = game
            for segment in path:gmatch("[^%.]+") do
                node = node:FindFirstChild(segment)
                if not node then
                    return nil
                end
            end
            return node
        end)
        if okWalk and typeof(found) == "Instance" and found:IsA("BasePart") then
            return found
        end
        -- Names that contain a dot split wrong above, so compare full names.
        local okParts, parts = pcall(NS.findAllBasePartsRecursive)
        if okParts and type(parts) == "table" then
            for _, part in ipairs(parts) do
                local okName, fullName = pcall(function()
                    return part:GetFullName()
                end)
                if okName and fullName == path then
                    return part
                end
            end
        end
        return nil
    end
    -- Defined later in this window; declared here so import code can call them.
    local writeNodeInputs, writeNodeData
    local function applyGraphSnapshotNode(target, node)
        if typeof(target) ~= "Instance" or not target:IsA("BasePart") then
            return false, "target is not a part"
        end
        local dataOk, dataErr = writeNodeData(target, node.data)
        if not dataOk then
            return false, dataErr
        end
        if type(node.inputSignalIds) == "table" then
            local inputOk, inputErr = writeNodeInputs(target, node.inputSignalIds)
            if not inputOk then
                return false, inputErr
            end
        end
        return true
    end
    local closeLuauPanel, closeGraphJsonPanel, closeGraphImportPanel
    local function openGraphJsonPanel()
        closeVacantPanel()
        closeHelp()
        closeTypeMenu()
        closeLuauPanel()
        closeGraphJsonPanel()
        graphJsonSource = graphSnapshotToJson()
        if type(graphJsonSource) ~= "string" then
            -- Delegate to the Model-tab logic-graph controls when those are available.
            if type(modelStatus) == "table" and modelStatus.Set then
                modelStatus:Set("Export logic graph from the Model tab to save the snapshot.")
            end
            graphJsonPanel = nil
            return
        end
        local savedPath = GRAPH_FOLDER .. "/LogicGraph.json"
        local saveNote = "Saved to " .. savedPath
        local saveOk = false
        if type(writefile) == "function" then
            if type(makefolder) == "function" then
                pcall(makefolder, GRAPH_FOLDER)
            end
            local wrote, writeErr = pcall(writefile, savedPath, graphJsonSource)
            saveOk = wrote == true
            if not saveOk then
                saveNote = "Save failed: " .. tostring(writeErr)
            end
        else
            saveNote = "This executor has no writefile; the snapshot was not saved."
        end
        local panel = Instance.new("Frame")
        graphJsonPanel = panel
        panel.Name = "GraphJsonWindow"
        panel.AnchorPoint = Vector2.new(0.5, 0.5)
        panel.Position = UDim2.fromScale(0.5, 0.5)
        panel.Size = UDim2.new(0.8, 0, 0.8, 0)
        panel.BackgroundColor3 = Color3.fromRGB(24, 29, 41)
        panel.BackgroundTransparency = 0.02
        panel.BorderSizePixel = 0
        panel.ZIndex = 64
        panel.Parent = background
        local panelCorner = Instance.new("UICorner")
        panelCorner.CornerRadius = UDim.new(0, 8)
        panelCorner.Parent = panel
        local panelStroke = Instance.new("UIStroke")
        panelStroke.Color = Color3.fromRGB(70, 82, 105)
        panelStroke.Thickness = 1
        panelStroke.Transparency = 0.1
        panelStroke.Parent = panel
        local panelTitle = Instance.new("TextLabel")
        panelTitle.Size = UDim2.new(1, -304, 0, 22)
        panelTitle.Position = UDim2.fromOffset(14, 10)
        panelTitle.BackgroundTransparency = 1
        panelTitle.Text = "Logic graph → JSON"
        panelTitle.TextColor3 = Color3.fromRGB(235, 240, 250)
        panelTitle.Font = Enum.Font.GothamBold
        panelTitle.TextSize = 14
        panelTitle.TextXAlignment = Enum.TextXAlignment.Left
        panelTitle.ZIndex = 65
        panelTitle.Parent = panel
        local panelStatus = Instance.new("TextLabel")
        panelStatus.Name = "GraphJsonStatus"
        panelStatus.Size = UDim2.new(1, -28, 0, 16)
        panelStatus.Position = UDim2.fromOffset(14, 33)
        panelStatus.BackgroundTransparency = 1
        panelStatus.Text = saveNote
        panelStatus.TextColor3 = saveOk and Color3.fromRGB(160, 255, 190) or Color3.fromRGB(255, 190, 150)
        panelStatus.Font = Enum.Font.Gotham
        panelStatus.TextSize = 11
        panelStatus.TextXAlignment = Enum.TextXAlignment.Left
        panelStatus.TextTruncate = Enum.TextTruncate.AtEnd
        panelStatus.ZIndex = 65
        panelStatus.Parent = panel
        local closeButton = Instance.new("TextButton")
        closeButton.Name = "GraphJsonClose"
        closeButton.Size = UDim2.fromOffset(54, 24)
        closeButton.Position = UDim2.new(1, -64, 0, 10)
        closeButton.BackgroundColor3 = Color3.fromRGB(34, 42, 58)
        closeButton.BorderSizePixel = 0
        closeButton.Text = "Close"
        closeButton.TextColor3 = Color3.fromRGB(220, 228, 242)
        closeButton.Font = Enum.Font.Gotham
        closeButton.TextSize = 12
        closeButton.AutoButtonColor = false
        closeButton.ZIndex = 66
        closeButton.Parent = panel
        local closeCorner = Instance.new("UICorner")
        closeCorner.CornerRadius = UDim.new(0, 4)
        closeCorner.Parent = closeButton
        closeButton.Activated:Connect(closeGraphJsonPanel)
    end
    closeGraphJsonPanel = function()
        if graphJsonPanel then
            graphJsonPanel:Destroy()
            graphJsonPanel = nil
        end
        graphJsonSource = nil
    end
    local function pointerInGraphJsonPanel()
        if not graphJsonPanel then
            return false
        end
        local mouse = UserInputService:GetMouseLocation()
        local topLeft, size = graphJsonPanel.AbsolutePosition, graphJsonPanel.AbsoluteSize
        return mouse.X >= topLeft.X and mouse.X <= topLeft.X + size.X
            and mouse.Y >= topLeft.Y and mouse.Y <= topLeft.Y + size.Y
    end
    local graphJsonButton = Instance.new("TextButton")
    graphJsonButton.Name = "ExportGraphJsonButton"
    graphJsonButton.Size = UDim2.fromOffset(92, 28)
    graphJsonButton.LayoutOrder = 3
    graphJsonButton.BackgroundColor3 = vacantBaseColor
    graphJsonButton.BorderSizePixel = 0
    graphJsonButton.Text = "→ JSON"
    graphJsonButton.TextColor3 = Color3.fromRGB(200, 210, 230)
    graphJsonButton.Font = Enum.Font.Gotham
    graphJsonButton.TextSize = 14
    graphJsonButton.AutoButtonColor = false
    graphJsonButton.ZIndex = 2
    graphJsonButton.Parent = buttonStrip
    local graphJsonCorner = Instance.new("UICorner")
    graphJsonCorner.CornerRadius = UDim.new(0, 6)
    graphJsonCorner.Parent = graphJsonButton
    local graphJsonStroke = Instance.new("UIStroke")
    graphJsonStroke.Color = Color3.fromRGB(70, 82, 105)
    graphJsonStroke.Thickness = 1
    graphJsonStroke.Transparency = 0.1
    graphJsonStroke.Parent = graphJsonButton
    graphJsonButton.MouseEnter:Connect(function()
        graphJsonButton.BackgroundColor3 = vacantHoverColor
    end)
    graphJsonButton.MouseLeave:Connect(function()
        graphJsonButton.BackgroundColor3 = vacantBaseColor
    end)
    graphJsonButton.Activated:Connect(function()
        if graphJsonPanel then
            closeGraphJsonPanel()
        else
            openGraphJsonPanel()
        end
    end)
    -- Editing mode: only available with btools or Admin rank or higher. When
    -- on, nodes get command editing, wiring and payload JSON editing.
    local editToastToken = 0
    local editToast = Instance.new("TextLabel")
    editToast.Name = "EditToast"
    editToast.AnchorPoint = Vector2.new(0.5, 0)
    editToast.Position = UDim2.new(0.5, 0, 0, 48)
    editToast.Size = UDim2.fromOffset(460, 24)
    editToast.BackgroundColor3 = Color3.fromRGB(24, 29, 41)
    editToast.BackgroundTransparency = 0.05
    editToast.BorderSizePixel = 0
    editToast.Font = Enum.Font.Gotham
    editToast.TextSize = 12
    editToast.TextColor3 = Color3.fromRGB(225, 235, 250)
    editToast.TextWrapped = true
    editToast.Visible = false
    editToast.ZIndex = 90
    editToast.Parent = background
    local function showEditToast(text, ok)
        editToastToken += 1
        local token = editToastToken
        editToast.Text = text
        editToast.TextColor3 = ok == false and Color3.fromRGB(255, 186, 150) or Color3.fromRGB(180, 245, 205)
        editToast.Visible = true
        task.delay(3, function()
            if editToastToken == token and editToast.Parent then
                editToast.Visible = false
            end
        end)
    end
    local editModeButton = Instance.new("TextButton")
    editModeButton.Name = "EditModeButton"
    editModeButton.Size = UDim2.fromOffset(104, 28)
    editModeButton.LayoutOrder = 5
    editModeButton.BackgroundColor3 = vacantBaseColor
    editModeButton.BorderSizePixel = 0
    editModeButton.Font = Enum.Font.Gotham
    editModeButton.TextSize = 13
    editModeButton.TextTruncate = Enum.TextTruncate.AtEnd
    editModeButton.AutoButtonColor = false
    editModeButton.ZIndex = 2
    editModeButton.Parent = buttonStrip
    local editCorner = Instance.new("UICorner")
    editCorner.CornerRadius = UDim.new(0, 6)
    editCorner.Parent = editModeButton
    local editStroke = Instance.new("UIStroke")
    editStroke.Color = Color3.fromRGB(70, 82, 105)
    editStroke.Thickness = 1
    editStroke.Transparency = 0.1
    editStroke.Parent = editModeButton
    local function syncEditModeButton()
        if graphEditMode then
            editModeButton.Text = "✎ Edit: ON"
            editModeButton.TextColor3 = Color3.new(1, 1, 1)
            editModeButton.BackgroundColor3 = Color3.fromRGB(46, 60, 84)
        elseif editAllowed then
            editModeButton.Text = "✎ Edit mode"
            editModeButton.TextColor3 = Color3.fromRGB(200, 210, 230)
            editModeButton.BackgroundColor3 = vacantBaseColor
        else
            editModeButton.Text = "✎ Edit (locked)"
            editModeButton.TextColor3 = Color3.fromRGB(120, 130, 150)
            editModeButton.BackgroundColor3 = vacantBaseColor
        end
    end
    editModeButton.MouseEnter:Connect(function()
        if graphEditMode or editAllowed then
            editModeButton.BackgroundColor3 = vacantHoverColor
        end
    end)
    editModeButton.MouseLeave:Connect(function()
        syncEditModeButton()
    end)
    editModeButton.Activated:Connect(function()
        local allowedNow, reasonNow = NS.hasBuildAccess()
        if not allowedNow then
            showEditToast("Editing is locked: needs btools or Admin rank or higher (" .. tostring(reasonNow) .. ").", false)
            return
        end
        editAllowed = true
        graphEditMode = not graphEditMode
        refreshLogicGraph()
    end)
    syncEditModeButton()
    -- Main logic-graph import method lives in the graph window. The Model tab
    -- routes to it, and NS.importGraphJson is the shared parser.
    local graphImportPanel, graphImportList, graphImportFiles, graphImportSelected = nil, nil, {}, 1
    local function buildGraphImportFileList()
        graphImportFiles = {}
        if type(listfiles) ~= "function" then
            return
        end
        local ok, files = pcall(listfiles, GRAPH_FOLDER)
        if not ok or type(files) ~= "table" then
            return
        end
        for _, entry in ipairs(files) do
            if type(entry) == "string" and entry:lower():sub(-5) == ".json" then
                graphImportFiles[#graphImportFiles + 1] = entry
            end
        end
        table.sort(graphImportFiles)
        graphImportSelected = math.max(1, math.min(graphImportSelected, #graphImportFiles == 0 and 1 or #graphImportFiles))
    end
    local function openGraphImportPanel()
        closeVacantPanel()
        closeHelp()
        closeTypeMenu()
        closeLuauPanel()
        closeGraphJsonPanel()
        closeGraphImportPanel()
        buildGraphImportFileList()
        local panel = Instance.new("Frame")
        graphImportPanel = panel
        panel.Name = "GraphImportWindow"
        panel.AnchorPoint = Vector2.new(0.5, 0.5)
        panel.Position = UDim2.fromScale(0.5, 0.5)
        panel.Size = UDim2.new(0.7, 0, 0.6, 0)
        panel.BackgroundColor3 = Color3.fromRGB(24, 29, 41)
        panel.BackgroundTransparency = 0.02
        panel.BorderSizePixel = 0
        panel.ZIndex = 64
        panel.Parent = background
        local panelCorner = Instance.new("UICorner")
        panelCorner.CornerRadius = UDim.new(0, 8)
        panelCorner.Parent = panel
        local panelStroke = Instance.new("UIStroke")
        panelStroke.Color = Color3.fromRGB(70, 82, 105)
        panelStroke.Thickness = 1
        panelStroke.Transparency = 0.1
        panelStroke.Parent = panel
        local panelTitle = Instance.new("TextLabel")
        panelTitle.Size = UDim2.new(1, -24, 0, 22)
        panelTitle.Position = UDim2.fromOffset(12, 10)
        panelTitle.BackgroundTransparency = 1
        panelTitle.Text = "Import logic graph"
        panelTitle.TextColor3 = Color3.fromRGB(235, 240, 250)
        panelTitle.Font = Enum.Font.GothamBold
        panelTitle.TextSize = 14
        panelTitle.TextXAlignment = Enum.TextXAlignment.Left
        panelTitle.ZIndex = 65
        panelTitle.Parent = panel
        local status = Instance.new("TextLabel")
        status.Name = "GraphImportStatus"
        status.Size = UDim2.new(1, -24, 0, 16)
        status.Position = UDim2.fromOffset(12, 33)
        status.BackgroundTransparency = 1
        status.Text = "Select a JSON snapshot and choose Import."
        status.TextColor3 = Color3.fromRGB(200, 210, 230)
        status.Font = Enum.Font.Gotham
        status.TextSize = 11
        status.TextXAlignment = Enum.TextXAlignment.Left
        status.TextTruncate = Enum.TextTruncate.AtEnd
        status.ZIndex = 65
        status.Parent = panel
        local scroll = Instance.new("ScrollingFrame")
        graphImportList = scroll
        scroll.Name = "GraphImportList"
        scroll.Position = UDim2.fromOffset(10, 56)
        scroll.Size = UDim2.new(1, -20, 0, 240)
        scroll.BackgroundColor3 = Color3.fromRGB(16, 20, 29)
        scroll.BorderSizePixel = 0
        scroll.ScrollBarThickness = 5
        scroll.ScrollBarImageColor3 = Color3.fromRGB(90, 105, 130)
        scroll.CanvasSize = UDim2.fromOffset(0, math.max(0, #graphImportFiles * 28 + 8))
        scroll.ZIndex = 65
        scroll.Parent = panel
        local listCorner = Instance.new("UICorner")
        listCorner.CornerRadius = UDim.new(0, 5)
        listCorner.Parent = scroll
        local listRows = Instance.new("Frame")
        listRows.Name = "GraphImportRows"
        listRows.Size = UDim2.new(1, 0, 1, 0)
        listRows.BackgroundTransparency = 1
        listRows.Parent = scroll
        local rowLayout = Instance.new("UIListLayout")
        rowLayout.Padding = UDim.new(0, 2)
        rowLayout.SortOrder = Enum.SortOrder.LayoutOrder
        rowLayout.Parent = listRows
        local rowPadding = Instance.new("UIPadding")
        rowPadding.PaddingLeft = UDim.new(0, 6)
        rowPadding.PaddingRight = UDim.new(0, 6)
        rowPadding.PaddingTop = UDim.new(0, 4)
        rowPadding.Parent = listRows
        local function refreshImportRows()
            for _, child in ipairs(listRows:GetChildren()) do
                child:Destroy()
            end
            for index, file in ipairs(graphImportFiles) do
                local row = Instance.new("TextButton")
                row.Size = UDim2.new(1, 0, 0, 24)
                row.BackgroundColor3 = index == graphImportSelected and Color3.fromRGB(46, 60, 84) or Color3.fromRGB(24, 29, 40)
                row.BorderSizePixel = 0
                row.Text = ""
                row.AutoButtonColor = false
                row.LayoutOrder = index
                row.ZIndex = 66
                row.Parent = listRows
                local corner = Instance.new("UICorner")
                corner.CornerRadius = UDim.new(0, 4)
                corner.Parent = row
                local text = Instance.new("TextLabel")
                text.Size = UDim2.new(1, -8, 1, 0)
                text.Position = UDim2.fromOffset(4, 0)
                text.BackgroundTransparency = 1
                text.Text = file
                text.TextColor3 = index == graphImportSelected and Color3.new(1, 1, 1) or Color3.fromRGB(210, 220, 236)
                text.Font = Enum.Font.Gotham
                text.TextSize = 13
                text.TextXAlignment = Enum.TextXAlignment.Left
                text.TextTruncate = Enum.TextTruncate.AtEnd
                text.ZIndex = 67
                text.Parent = row
                row.MouseEnter:Connect(function()
                    if index ~= graphImportSelected then
                        row.BackgroundColor3 = Color3.fromRGB(40, 50, 70)
                    end
                end)
                row.MouseLeave:Connect(function()
                    if index ~= graphImportSelected then
                        row.BackgroundColor3 = Color3.fromRGB(24, 29, 40)
                    end
                end)
                row.Activated:Connect(function()
                    graphImportSelected = index
                    for _, child in ipairs(listRows:GetChildren()) do
                        if child:IsA("TextButton") then
                            local rowIndex = child.LayoutOrder
                            local shouldSelect = rowIndex == graphImportSelected
                            child.BackgroundColor3 = shouldSelect and Color3.fromRGB(46, 60, 84) or Color3.fromRGB(24, 29, 40)
                            local rowText = child:FindFirstChildWhichIsA("TextLabel")
                            if rowText then
                                rowText.TextColor3 = shouldSelect and Color3.new(1, 1, 1) or Color3.fromRGB(210, 220, 236)
                            end
                        end
                    end
                end)
            end
        end
        refreshImportRows()
        local importButton = Instance.new("TextButton")
        importButton.Name = "GraphImportApply"
        importButton.Size = UDim2.fromOffset(80, 24)
        importButton.Position = UDim2.new(1, -174, 0, 10)
        importButton.BackgroundColor3 = Color3.fromRGB(46, 60, 84)
        importButton.BorderSizePixel = 0
        importButton.Text = "Import"
        importButton.TextColor3 = Color3.fromRGB(220, 228, 242)
        importButton.Font = Enum.Font.Gotham
        importButton.TextSize = 12
        importButton.AutoButtonColor = false
        importButton.ZIndex = 66
        importButton.Parent = panel
        local importCorner = Instance.new("UICorner")
        importCorner.CornerRadius = UDim.new(0, 4)
        importCorner.Parent = importButton
        importButton.MouseEnter:Connect(function()
            importButton.BackgroundColor3 = Color3.fromRGB(60, 76, 104)
        end)
        importButton.MouseLeave:Connect(function()
            importButton.BackgroundColor3 = Color3.fromRGB(46, 60, 84)
        end)
        local closeButton = Instance.new("TextButton")
        closeButton.Name = "GraphImportClose"
        closeButton.Size = UDim2.fromOffset(54, 24)
        closeButton.Position = UDim2.new(1, -116, 0, 10)
        closeButton.BackgroundColor3 = Color3.fromRGB(34, 42, 58)
        closeButton.BorderSizePixel = 0
        closeButton.Text = "Close"
        closeButton.TextColor3 = Color3.fromRGB(220, 228, 242)
        closeButton.Font = Enum.Font.Gotham
        closeButton.TextSize = 12
        closeButton.AutoButtonColor = false
        closeButton.ZIndex = 66
        closeButton.Parent = panel
        local closeCorner = Instance.new("UICorner")
        closeCorner.CornerRadius = UDim.new(0, 4)
        closeCorner.Parent = closeButton
        closeButton.MouseEnter:Connect(function()
            closeButton.BackgroundColor3 = Color3.fromRGB(48, 58, 78)
        end)
        closeButton.MouseLeave:Connect(function()
            closeButton.BackgroundColor3 = Color3.fromRGB(34, 42, 58)
        end)
        closeButton.Activated:Connect(closeGraphImportPanel)
        local function setImportStatus(text, ok)
            status.Text = text
            status.TextColor3 = ok and Color3.fromRGB(160, 255, 190)
                or Color3.fromRGB(255, 190, 150)
        end
        local function refreshImportRowsOnly()
            for _, child in ipairs(listRows:GetChildren()) do
                if child:IsA("TextButton") then
                    local rowIndex = child.LayoutOrder
                    local shouldSelect = rowIndex == graphImportSelected
                    child.BackgroundColor3 = shouldSelect and Color3.fromRGB(46, 60, 84) or Color3.fromRGB(24, 29, 40)
                    local rowText = child:FindFirstChildWhichIsA("TextLabel")
                    if rowText then
                        rowText.TextColor3 = shouldSelect and Color3.new(1, 1, 1) or Color3.fromRGB(210, 220, 236)
                    end
                end
            end
            scroll.CanvasSize = UDim2.fromOffset(0, math.max(0, #graphImportFiles * 28 + 8))
        end
        importButton.Activated:Connect(function()
            local file = graphImportFiles[graphImportSelected]
            if type(file) ~= "string" then
                setImportStatus("No file selected.", false)
                return
            end
            local readOk, raw = pcall(readfile, file)
            if not readOk or type(raw) ~= "string" or raw == "" then
                setImportStatus("Could not read " .. file .. ".", false)
                return
            end
            local nodes, errorText = graphJsonToNodes(raw)
            if not nodes then
                setImportStatus("Bad snapshot: " .. tostring(errorText), false)
                return
            end
            local applied = 0
            local missing = 0
            local failed = 0
            local lastError = nil
            for _, node in ipairs(nodes) do
                local target = graphFindPartByPath(node.part)
                if target then
                    local okApply, applyError = applyGraphSnapshotNode(target, node)
                    if okApply then
                        applied += 1
                    else
                        failed += 1
                        lastError = applyError
                    end
                else
                    missing += 1
                end
            end
            if applied > 0 then
                graphPendingState = {
                    size = background.AbsoluteSize,
                    position = background.Position,
                    contentPosition = content.Position,
                    scale = scale.Scale,
                }
                NS.openLogicGraph()
                local summary = ("Imported %d node(s); %d part(s) not found."):format(applied, missing)
                if failed > 0 then
                    summary = summary .. (" %d failed (%s)."):format(failed, tostring(lastError))
                end
                setImportStatus(summary, failed == 0)
            else
                if failed > 0 then
                    setImportStatus(("Import failed for %d part(s): %s"):format(failed, tostring(lastError)), false)
                else
                    setImportStatus("No matching parts found for any node.", false)
                end
            end
        end)
        local refreshButton = Instance.new("TextButton")
        refreshButton.Name = "GraphImportRefresh"
        refreshButton.Size = UDim2.fromOffset(80, 24)
        refreshButton.Position = UDim2.new(1, -94, 0, 33)
        refreshButton.BackgroundColor3 = Color3.fromRGB(34, 42, 58)
        refreshButton.BorderSizePixel = 0
        refreshButton.Text = "Refresh list"
        refreshButton.TextColor3 = Color3.fromRGB(220, 228, 242)
        refreshButton.Font = Enum.Font.Gotham
        refreshButton.TextSize = 11
        refreshButton.AutoButtonColor = false
        refreshButton.ZIndex = 66
        refreshButton.Parent = panel
        local refreshCorner = Instance.new("UICorner")
        refreshCorner.CornerRadius = UDim.new(0, 4)
        refreshCorner.Parent = refreshButton
        refreshButton.MouseEnter:Connect(function()
            refreshButton.BackgroundColor3 = Color3.fromRGB(48, 58, 78)
        end)
        refreshButton.MouseLeave:Connect(function()
            refreshButton.BackgroundColor3 = Color3.fromRGB(34, 42, 58)
        end)
        refreshButton.Activated:Connect(function()
            buildGraphImportFileList()
            refreshImportRowsOnly()
            setImportStatus(("Found %d snapshot(s) in %s."):format(#graphImportFiles, GRAPH_FOLDER), true)
        end)
        if #graphImportFiles == 0 then
            setImportStatus("No JSON snapshots in " .. GRAPH_FOLDER .. ".", false)
        else
            setImportStatus(("Found %d snapshot(s) in %s."):format(#graphImportFiles, GRAPH_FOLDER), true)
        end
    end
    closeGraphImportPanel = function()
        if graphImportPanel then
            graphImportPanel:Destroy()
            graphImportPanel = nil
        end
        graphImportList = nil
        graphImportFiles = {}
        graphImportSelected = 1
    end
    local function pointerInGraphImportPanel()
        if not graphImportPanel then
            return false
        end
        local mouse = UserInputService:GetMouseLocation()
        local topLeft, size = graphImportPanel.AbsolutePosition, graphImportPanel.AbsoluteSize
        return mouse.X >= topLeft.X and mouse.X <= topLeft.X + size.X
            and mouse.Y >= topLeft.Y and mouse.Y <= topLeft.Y + size.Y
    end
    local graphImportButton = Instance.new("TextButton")
    graphImportButton.Name = "ImportGraphJsonButton"
    graphImportButton.Size = UDim2.fromOffset(92, 28)
    graphImportButton.LayoutOrder = 4
    graphImportButton.BackgroundColor3 = vacantBaseColor
    graphImportButton.BorderSizePixel = 0
    graphImportButton.Text = "Import JSON"
    graphImportButton.TextColor3 = Color3.fromRGB(200, 210, 230)
    graphImportButton.Font = Enum.Font.Gotham
    graphImportButton.TextSize = 13
    graphImportButton.AutoButtonColor = false
    graphImportButton.ZIndex = 2
    graphImportButton.Parent = buttonStrip
    local graphImportCorner = Instance.new("UICorner")
    graphImportCorner.CornerRadius = UDim.new(0, 6)
    graphImportCorner.Parent = graphImportButton
    local graphImportStroke = Instance.new("UIStroke")
    graphImportStroke.Color = Color3.fromRGB(70, 82, 105)
    graphImportStroke.Thickness = 1
    graphImportStroke.Transparency = 0.1
    graphImportStroke.Parent = graphImportButton
    graphImportButton.MouseEnter:Connect(function()
        graphImportButton.BackgroundColor3 = vacantHoverColor
    end)
    graphImportButton.MouseLeave:Connect(function()
        graphImportButton.BackgroundColor3 = vacantBaseColor
    end)
    graphImportButton.Activated:Connect(function()
        if graphImportPanel then
            closeGraphImportPanel()
        else
            openGraphImportPanel()
        end
    end)
    local function openGraphImportFromModelTab()
        openGraphImportPanel()
    end
    closeLuauPanel = function()
        if luauPanel then
            luauPanel:Destroy()
            luauPanel = nil
        end
    end
    local function pointerInLuauPanel()
        if not luauPanel then
            return false
        end
        local mouse = UserInputService:GetMouseLocation()
        local topLeft, size = luauPanel.AbsolutePosition, luauPanel.AbsoluteSize
        return mouse.X >= topLeft.X and mouse.X <= topLeft.X + size.X
            and mouse.Y >= topLeft.Y and mouse.Y <= topLeft.Y + size.Y
    end
    local function openLuauPanel()
        closeVacantPanel()
        closeHelp()
        closeTypeMenu()
        closeLuauPanel()
        luauSource = NS.graphToLuau(graphNodes)
        luauPanel = Instance.new("Frame")
        luauPanel.Name = "LuauExportWindow"
        luauPanel.AnchorPoint = Vector2.new(0.5, 0.5)
        luauPanel.Position = UDim2.fromScale(0.5, 0.5)
        luauPanel.Size = UDim2.new(0.8, 0, 0.8, 0)
        luauPanel.BackgroundColor3 = Color3.fromRGB(24, 29, 41)
        luauPanel.BackgroundTransparency = 0.02
        luauPanel.BorderSizePixel = 0
        luauPanel.ZIndex = 64
        luauPanel.Parent = background
        local panelCorner = Instance.new("UICorner")
        panelCorner.CornerRadius = UDim.new(0, 8)
        panelCorner.Parent = luauPanel
        local panelStroke = Instance.new("UIStroke")
        panelStroke.Color = Color3.fromRGB(70, 82, 105)
        panelStroke.Thickness = 1
        panelStroke.Transparency = 0.1
        panelStroke.Parent = luauPanel
        local panelTitle = Instance.new("TextLabel")
        panelTitle.Size = UDim2.new(1, -352, 0, 22)
        panelTitle.Position = UDim2.fromOffset(14, 10)
        panelTitle.BackgroundTransparency = 1
        panelTitle.Text = "Logic graph → Luau"
        panelTitle.TextColor3 = Color3.fromRGB(235, 240, 250)
        panelTitle.Font = Enum.Font.GothamBold
        panelTitle.TextSize = 14
        panelTitle.TextXAlignment = Enum.TextXAlignment.Left
        panelTitle.ZIndex = 65
        panelTitle.Parent = luauPanel
        local panelStatus = Instance.new("TextLabel")
        panelStatus.Name = "LuauStatus"
        panelStatus.Size = UDim2.new(1, -28, 0, 16)
        panelStatus.Position = UDim2.fromOffset(14, 33)
        panelStatus.BackgroundTransparency = 1
        panelStatus.Text = "Choose View in editor (no save) or Save (MAS_Code/LogicGraph.luau)."
        panelStatus.TextColor3 = Color3.fromRGB(200, 210, 230)
        panelStatus.Font = Enum.Font.Gotham
        panelStatus.TextSize = 11
        panelStatus.TextXAlignment = Enum.TextXAlignment.Left
        panelStatus.TextTruncate = Enum.TextTruncate.AtEnd
        panelStatus.ZIndex = 65
        panelStatus.Parent = luauPanel
        local function makePanelButton(name, text, width, rightOffset)
            local button = Instance.new("TextButton")
            button.Name = name
            button.Size = UDim2.fromOffset(width, 24)
            button.Position = UDim2.new(1, rightOffset, 0, 10)
            button.BackgroundColor3 = Color3.fromRGB(34, 42, 58)
            button.BorderSizePixel = 0
            button.Text = text
            button.TextColor3 = Color3.fromRGB(220, 228, 242)
            button.Font = Enum.Font.Gotham
            button.TextSize = 12
            button.AutoButtonColor = false
            button.ZIndex = 66
            button.Parent = luauPanel
            local corner = Instance.new("UICorner")
            corner.CornerRadius = UDim.new(0, 4)
            corner.Parent = button
            button.MouseEnter:Connect(function()
                button.BackgroundColor3 = Color3.fromRGB(48, 58, 78)
            end)
            button.MouseLeave:Connect(function()
                button.BackgroundColor3 = Color3.fromRGB(34, 42, 58)
            end)
            return button
        end
        local refreshButton = makePanelButton("LuauRefresh", "Refresh", 62, -334)
        local viewButton = makePanelButton("LuauViewInEditor", "View in editor", 96, -270)
        local saveButton = makePanelButton("LuauSave", "Save", 48, -168)
        local copyButton = makePanelButton("LuauCopy", "Copy", 48, -114)
        local panelClose = makePanelButton("LuauClose", "Close", 52, -60)
        local scroll = Instance.new("ScrollingFrame")
        scroll.Name = "LuauScroll"
        scroll.Position = UDim2.fromOffset(10, 56)
        scroll.Size = UDim2.new(1, -20, 1, -66)
        scroll.BackgroundColor3 = Color3.fromRGB(16, 20, 29)
        scroll.BorderSizePixel = 0
        scroll.ScrollBarThickness = 5
        scroll.ScrollBarImageColor3 = Color3.fromRGB(90, 105, 130)
        scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
        scroll.CanvasSize = UDim2.fromOffset(0, 0)
        scroll.ZIndex = 65
        scroll.Parent = luauPanel
        local scrollCorner = Instance.new("UICorner")
        scrollCorner.CornerRadius = UDim.new(0, 5)
        scrollCorner.Parent = scroll
        local body = Instance.new("TextLabel")
        body.Name = "LuauBody"
        body.Position = UDim2.fromOffset(8, 8)
        body.Size = UDim2.new(1, -16, 0, 0)
        body.AutomaticSize = Enum.AutomaticSize.Y
        body.BackgroundTransparency = 1
        body.Font = Enum.Font.Code
        body.TextSize = 13
        body.TextColor3 = Color3.fromRGB(198, 224, 255)
        body.TextXAlignment = Enum.TextXAlignment.Left
        body.TextYAlignment = Enum.TextYAlignment.Top
        body.TextWrapped = true
        body.Text = luauSource
        body.ZIndex = 66
        body.Parent = scroll
        local function setLuauStatus(text, ok)
            panelStatus.Text = text
            panelStatus.TextColor3 = ok and Color3.fromRGB(160, 255, 190)
                or Color3.fromRGB(255, 190, 150)
        end
        local function regenerate()
            luauSource = NS.graphToLuau(graphNodes)
            body.Text = luauSource
            return luauSource
        end
        refreshButton.Activated:Connect(function()
            regenerate()
            setLuauStatus("Refreshed from the current graph.", true)
        end)
        viewButton.Activated:Connect(function()
            if type(editorOpenText) ~= "function" then
                setLuauStatus("The Editor tab is not available in this window.", false)
                return
            end
            regenerate()
            local okOpen, pathOrErr = pcall(editorOpenText, "LogicGraph.luau", luauSource)
            if not okOpen or not pathOrErr then
                setLuauStatus("Could not open the editor: " .. tostring(pathOrErr), false)
                return
            end
            setLuauStatus("Opened " .. tostring(pathOrErr) .. " in the Editor tab. It is not saved yet.", true)
        end)
        saveButton.Activated:Connect(function()
            if type(writefile) ~= "function" then
                setLuauStatus("Not saved: writefile is not available in this executor.", false)
                return
            end
            if type(makefolder) == "function" then
                pcall(makefolder, "MAS_Code")
            end
            regenerate()
            local ok, err = pcall(writefile, "MAS_Code/LogicGraph.luau", luauSource)
            if ok then
                setLuauStatus("Saved to MAS_Code/LogicGraph.luau", true)
            else
                setLuauStatus("Save failed: " .. tostring(err), false)
            end
        end)
        copyButton.Activated:Connect(function()
            if type(setclipboard) ~= "function" then
                setLuauStatus("setclipboard is not available in this executor.", false)
                return
            end
            regenerate()
            local ok = pcall(setclipboard, luauSource)
            setLuauStatus(ok and "Copied the Luau script." or "Copy failed.", ok)
        end)
        panelClose.Activated:Connect(closeLuauPanel)
    end
    luauButton.Activated:Connect(function()
        if luauPanel then
            closeLuauPanel()
        else
            openLuauPanel()
        end
    end)
    local function pointerInVacantPanel()
        if not vacantPanel then
            return false
        end
        local mouse = UserInputService:GetMouseLocation()
        local topLeft, size = vacantPanel.AbsolutePosition, vacantPanel.AbsoluteSize
        return mouse.X >= topLeft.X and mouse.X <= topLeft.X + size.X
            and mouse.Y >= topLeft.Y and mouse.Y <= topLeft.Y + size.Y
    end
    local viewport = Instance.new("Frame")
    viewport.Position = UDim2.fromOffset(0, 82)
    viewport.Size = UDim2.new(1, 0, 1, -82)
    viewport.BackgroundColor3 = Color3.fromRGB(18, 22, 32)
    local canvasTint = Instance.new("UIGradient")
    canvasTint.Rotation = 90
    canvasTint.Color = ColorSequence.new(Color3.fromRGB(27, 33, 47), Color3.fromRGB(12, 15, 22))
    canvasTint.Parent = viewport
    viewport.ClipsDescendants = true
    viewport.Active = true
    viewport.Parent = background
    local resizeGrip = Instance.new("TextButton")
    resizeGrip.Name = "ResizeGrip"
    resizeGrip.Size = UDim2.fromOffset(26, 26)
    resizeGrip.AnchorPoint = Vector2.new(1, 1)
    resizeGrip.Position = UDim2.new(1, -2, 1, -2)
    resizeGrip.BackgroundColor3 = Color3.fromRGB(70, 85, 115)
    resizeGrip.BackgroundTransparency = 0.15
    resizeGrip.Text = "◢"
    resizeGrip.TextColor3 = Color3.new(1, 1, 1)
    resizeGrip.TextSize = 18
    resizeGrip.Font = Enum.Font.Code
    resizeGrip.ZIndex = 30
    resizeGrip.Parent = background
    local gripStroke = Instance.new("UIStroke")
    gripStroke.Color = Color3.fromRGB(225, 235, 255)
    gripStroke.Transparency = 0.55
    gripStroke.Thickness = 1
    gripStroke.Parent = resizeGrip
    resizeGrip.MouseEnter:Connect(function()
        resizeGrip.BackgroundColor3 = Color3.fromRGB(95, 115, 155)
    end)
    resizeGrip.MouseLeave:Connect(function()
        resizeGrip.BackgroundColor3 = Color3.fromRGB(70, 85, 115)
    end)
    content = Instance.new("Frame")
    content.Name = "GraphContent"
    content.Size = UDim2.fromOffset(graphWidth, graphHeight)
    content.Position = (layout and layout.contentPosition) or UDim2.fromOffset(40, 40)
    content.BackgroundTransparency = 1
    content.Parent = viewport
    scale = Instance.new("UIScale")
    scale.Scale = (layout and layout.scale) or 1
    scale.Parent = content
    local minimized = false
    local lastExpandedSize = background.Size
    local lastExpandedPos = background.Position
    background:GetPropertyChangedSignal("Size"):Connect(function()
        if not minimized and background.Size.Y.Offset > 60 then
            lastExpandedSize = background.Size
        end
    end)
    local function closeGraphPanels()
        if closeVacantPanel then pcall(closeVacantPanel) end
        if closeLuauPanel then pcall(closeLuauPanel) end
        if closeGraphJsonPanel then pcall(closeGraphJsonPanel) end
        if closeGraphImportPanel then pcall(closeGraphImportPanel) end
        if closeHelp then pcall(closeHelp) end
        if closeTypeMenu then pcall(closeTypeMenu) end
    end
    local function expandWindow()
        minimized = false
        header.Visible = true
        toolbar.Visible = true
        viewport.Visible = true
        resizeGrip.Visible = true
        miniLogo.Visible = false
        background.Size = lastExpandedSize
        background.Position = lastExpandedPos
    end
    local function minimizeWindow()
        minimized = true
        lastExpandedSize = background.Size
        lastExpandedPos = background.Position
        closeGraphPanels()
        header.Visible = false
        toolbar.Visible = false
        viewport.Visible = false
        resizeGrip.Visible = false
        miniLogo.Visible = true
        background.Size = UDim2.fromOffset(math.max(background.AbsoluteSize.X, 480), 45)
        background.Position = UDim2.new(0.5, 0, 0, 30)
    end
    minimizeButton.Activated:Connect(function()
        if minimized then
            expandWindow()
        else
            minimizeWindow()
        end
    end)
    graphCurrent = {
        background = background,
        content = content,
        scale = scale,
        updateWireVisibility = updateGraphWireVisibility,
    }
    -- Zoom helpers shared by the mouse wheel and the toolbar zoom buttons.
    -- setGraphZoom keeps the world point under the cursor (or the viewport
    -- centre when no cursor is given) fixed while the scale changes.
    local function setGraphZoom(newScale, cursorX, cursorY)
        local oldScale = scale.Scale
        if newScale == oldScale then
            return
        end
        if not cursorX then
            local mouse = UserInputService:GetMouseLocation()
            local topLeft = viewport.AbsolutePosition
            local viewSize = viewport.AbsoluteSize
            local mx = mouse.X - topLeft.X
            local my = mouse.Y - topLeft.Y
            if mx < 0 or mx > viewSize.X or my < 0 or my > viewSize.Y then
                mx = viewSize.X / 2
                my = viewSize.Y / 2
            end
            cursorX = mx
            cursorY = my
        end
        local offsetX, offsetY = content.Position.X.Offset, content.Position.Y.Offset
        content.Position = UDim2.fromOffset(
            cursorX - (cursorX - offsetX) * newScale / oldScale,
            cursorY - (cursorY - offsetY) * newScale / oldScale)
        scale.Scale = newScale
    end
    local function zoomGraphBy(factor)
        local newScale = math.clamp(scale.Scale * factor, 0.08, 8)
        setGraphZoom(newScale)
    end
    -- A fresh open fits every node (the whole tree, roots included) inside the
    -- canvas and centres it, so the graph never opens on empty space. Refresh
    -- keeps the camera you were looking at.
    local function fitGraphToView()
        if not background.Parent then
            return true
        end
        local viewSize = viewport.AbsoluteSize
        if viewSize.X < 1 or viewSize.Y < 1 then
            return false
        end
        local minX, minY, maxX, maxY
        for index = 1, #graphNodes do
            local position = positions[index]
            if position then
                local left = position.x - nodeWidth / 2
                local right = position.x + nodeWidth / 2
                local top = position.y - nodeHeight / 2
                local bottom = position.y + nodeHeight / 2
                minX = minX and math.min(minX, left) or left
                maxX = maxX and math.max(maxX, right) or right
                minY = minY and math.min(minY, top) or top
                maxY = maxY and math.max(maxY, bottom) or bottom
            end
        end
        if not minX then
            return true
        end
        local pad = 28
        local graphW = math.max(1, maxX - minX)
        local graphH = math.max(1, maxY - minY)
        local fitScale = math.clamp(math.min(
            (viewSize.X - pad * 2) / graphW,
            (viewSize.Y - pad * 2) / graphH
        ), 0.08, 1)
        scale.Scale = fitScale
        local centreX = (minX + maxX) / 2
        local centreY = (minY + maxY) / 2
        content.Position = UDim2.fromOffset(
            viewSize.X / 2 - centreX * fitScale,
            viewSize.Y / 2 - centreY * fitScale
        )
        return true
    end
    if not pendingCamera then
        task.spawn(function()
            for _ = 1, 30 do
                if fitGraphToView() then
                    break
                end
                task.wait()
            end
        end)
    end
    -- Toolbar zoom buttons: Zoom Out, Zoom In and Fit. They share the same
    -- zoom code as the mouse wheel.
    local function makeZoomButton(text, layoutOrder, callback)
        local zoomButton = Instance.new("TextButton")
        zoomButton.Name = "GraphZoomButton"
        zoomButton.Size = UDim2.fromOffset(92, 28)
        zoomButton.LayoutOrder = layoutOrder
        zoomButton.BackgroundColor3 = Color3.fromRGB(26, 33, 46)
        zoomButton.BackgroundTransparency = 0.15
        zoomButton.BorderSizePixel = 0
        zoomButton.Text = text
        zoomButton.TextColor3 = Color3.fromRGB(206, 220, 240)
        zoomButton.Font = Enum.Font.Gotham
        zoomButton.TextSize = 13
        zoomButton.AutoButtonColor = false
        zoomButton.ZIndex = 2
        zoomButton.Parent = buttonStrip
        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(0, 6)
        corner.Parent = zoomButton
        local stroke = Instance.new("UIStroke")
        stroke.Color = Color3.fromRGB(70, 82, 105)
        stroke.Thickness = 1
        stroke.Transparency = 0.1
        stroke.Parent = zoomButton
        zoomButton.MouseEnter:Connect(function()
            zoomButton.BackgroundColor3 = Color3.fromRGB(48, 62, 88)
        end)
        zoomButton.MouseLeave:Connect(function()
            zoomButton.BackgroundColor3 = Color3.fromRGB(26, 33, 46)
        end)
        zoomButton.Activated:Connect(callback)
        return zoomButton
    end
    makeZoomButton("Zoom Out", 7, function()
        zoomGraphBy(1 / 1.2)
    end)
    makeZoomButton("Zoom In", 8, function()
        zoomGraphBy(1.2)
    end)
    makeZoomButton("Fit", 9, function()
        fitGraphToView()
    end)
    -- Constellation backdrop: a few drifting dots linked to close neighbours,
    -- drawn behind the canvas so the graph is not a flat dark rectangle.
    local constellation = Instance.new("Frame")
    constellation.Name = "Constellation"
    constellation.Size = UDim2.fromScale(1, 1)
    constellation.BackgroundTransparency = 1
    -- Global ZIndexBehaviour: 0 would sit under the opaque window background.
    constellation.ZIndex = 1
    constellation.Parent = viewport
    local GRID_COLUMNS = 10
    local GRID_ROWS = 4
    local DOT_COUNT = GRID_COLUMNS * GRID_ROWS
    local MAX_LINKS = 40
    local constellationDots = {}
    local constellationLines = {}
    local constellationRandom = Random.new()
    for index = 1, DOT_COUNT do
        local dot = Instance.new("Frame")
        local dotSize = index % 6 == 0 and 4 or 3
        dot.Size = UDim2.fromOffset(dotSize, dotSize)
        dot.AnchorPoint = Vector2.new(0.5, 0.5)
        dot.BackgroundColor3 = Color3.fromRGB(150, 172, 205)
        dot.BackgroundTransparency = 0.3 + constellationRandom:NextNumber() * 0.3
        dot.BorderSizePixel = 0
        dot.ZIndex = 1
        dot.Parent = constellation
        local angle = constellationRandom:NextNumber(0, math.pi * 2)
        local speed = 0.0016 + constellationRandom:NextNumber() * 0.0026
        local column = (index - 1) % GRID_COLUMNS
        local row = math.floor((index - 1) / GRID_COLUMNS)
        constellationDots[index] = {
            frame = dot,
            x = (column + 0.15 + constellationRandom:NextNumber() * 0.7) / GRID_COLUMNS,
            y = (row + 0.15 + constellationRandom:NextNumber() * 0.7) / GRID_ROWS,
            vx = math.cos(angle) * speed,
            vy = math.sin(angle) * speed,
        }
    end
    local function constellationLine(index)
        local line = constellationLines[index]
        if not line then
            line = Instance.new("Frame")
            line.AnchorPoint = Vector2.new(0, 0.5)
            line.BorderSizePixel = 0
            line.BackgroundColor3 = Color3.fromRGB(140, 165, 205)
            line.ZIndex = 1
            line.Parent = constellation
            constellationLines[index] = line
        end
        return line
    end
    local constellationClock = 0
    local constellationConnection = game:GetService("RunService").Heartbeat:Connect(function()
        local now = os.clock()
        if not settings.graphAnimateBackground then
            constellationClock = now
            return
        end
        local step = now - constellationClock
        if step < 0.05 then
            return
        end
        constellationClock = now
        local size = viewport.AbsoluteSize
        if size.X < 2 or size.Y < 2 then
            return
        end
        step = math.min(step, 0.25)
        local aspect = size.X / size.Y
        for _, dot in ipairs(constellationDots) do
            dot.x = dot.x + dot.vx * step
            dot.y = dot.y + dot.vy * step
            if dot.x < 0 then
                dot.x, dot.vx = 0, -dot.vx
            elseif dot.x > 1 then
                dot.x, dot.vx = 1, -dot.vx
            end
            if dot.y < 0 then
                dot.y, dot.vy = 0, -dot.vy
            elseif dot.y > 1 then
                dot.y, dot.vy = 1, -dot.vy
            end
            dot.frame.Position = UDim2.fromScale(dot.x, dot.y)
        end
        local used = 0
        local linked = {}
        for first = 1, DOT_COUNT do
            local a = constellationDots[first]
            local nearest, nearestDistance = nil, math.huge
            for other = 1, DOT_COUNT do
                if other ~= first then
                    local b = constellationDots[other]
                    local dx = (a.x - b.x) * aspect
                    local dy = a.y - b.y
                    local distance = math.sqrt(dx * dx + dy * dy)
                    if distance < nearestDistance then
                        nearest, nearestDistance = other, distance
                    end
                end
            end
            local candidates = {
                { index = nearest, distance = nearestDistance },
            }
            for _, candidate in ipairs(candidates) do
                local second = candidate.index
                if second and second > first and used < MAX_LINKS then
                    local key = first * 1000 + second
                    if not linked[key] then
                        linked[key] = true
                        used = used + 1
                        local b = constellationDots[second]
                        local x1, y1 = a.x * size.X, a.y * size.Y
                        local x2, y2 = b.x * size.X, b.y * size.Y
                        local length = math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2)
                        local line = constellationLine(used)
                        line.Visible = length >= 1
                        line.Position = UDim2.fromOffset(x1, y1)
                        line.Size = UDim2.fromOffset(math.max(length, 1), 1)
                        line.Rotation = math.deg(math.atan2(y2 - y1, x2 - x1))
                        line.BackgroundTransparency = 0.7 + 0.18 * math.min(candidate.distance, 1)
                    end
                end
            end
        end
        for index = used + 1, #constellationLines do
            constellationLines[index].Visible = false
        end
    end)
    -- Rebuild from the current workspace state without losing the window rect
    -- or the current pan/zoom, since a build keeps changing while it is open.
    refresh.Activated:Connect(function()
        refreshLogicGraph()
    end)
    local function addSegment(x1, y1, x2, y2, thickness)
        local dx, dy = x2 - x1, y2 - y1
        local length = math.sqrt(dx * dx + dy * dy)
        if length < 1 then
            return
        end
        local line = Instance.new("Frame")
        line.BorderSizePixel = 0
        line.BackgroundColor3 = Color3.fromRGB(65, 205, 220)
        line.AnchorPoint = Vector2.new(0.5, 0.5)
        line.Position = UDim2.fromOffset((x1 + x2) / 2, (y1 + y2) / 2)
        line.Size = UDim2.fromOffset(length, thickness or 3)
        line.Rotation = math.deg(math.atan2(dy, dx))
        line.Visible = settings.graphShowWires
        line.Parent = content
        graphWireFrames[#graphWireFrames + 1] = line
    end
    for sourceIndex, targets in ipairs(adjacency) do
        local sourcePosition = positions[sourceIndex]
        for _, targetIndex in ipairs(targets) do
            local targetPosition = positions[targetIndex]
            if sourceIndex == targetIndex then
                local radius = 48
                local previousX, previousY
                for step = 0, 12 do
                    local angle = (step / 12) * math.pi * 2
                    local x = sourcePosition.x + math.cos(angle) * radius
                    local y = sourcePosition.y - 42 + math.sin(angle) * radius
                    if previousX then
                        addSegment(previousX, previousY, x, y, 3)
                    end
                    previousX, previousY = x, y
                end
            else
                local dx = targetPosition.x - sourcePosition.x
                local dy = targetPosition.y - sourcePosition.y
                local length = math.sqrt(dx * dx + dy * dy)
                if length > 0 then
                    local ux, uy = dx / length, dy / length
                    local startX = sourcePosition.x + ux * (nodeWidth / 2)
                    local startY = sourcePosition.y + uy * (nodeHeight / 2)
                    local endX = targetPosition.x - ux * (nodeWidth / 2)
                    local endY = targetPosition.y - uy * (nodeHeight / 2)
                    addSegment(startX, startY, endX, endY, 3)
                    local arrowLength, arrowWidth = 13, 7
                    addSegment(endX, endY, endX - ux * arrowLength - uy * arrowWidth,
                        endY - uy * arrowLength + ux * arrowWidth, 3)
                    addSegment(endX, endY, endX - ux * arrowLength + uy * arrowWidth,
                        endY - uy * arrowLength - ux * arrowWidth, 3)
                end
            end
        end
    end
    -- One shared card for the (i) buttons: it lists the signals a node listens
    -- to and the signals it sends, without cluttering every node.
    local signalCard = Instance.new("Frame")
    signalCard.Name = "SignalCard"
    signalCard.Size = UDim2.fromOffset(210, 64)
    signalCard.BackgroundColor3 = Color3.fromRGB(16, 21, 31)
    signalCard.BackgroundTransparency = 0.02
    signalCard.BorderSizePixel = 0
    signalCard.Visible = false
    signalCard.ZIndex = 45
    -- Parented to the screen, not the canvas: the card must not shrink with the
    -- graph zoom, and it never gets clipped by the viewport.
    signalCard.Parent = screen
    local cardCorner = Instance.new("UICorner")
    cardCorner.CornerRadius = UDim.new(0, 6)
    cardCorner.Parent = signalCard
    local cardStroke = Instance.new("UIStroke")
    cardStroke.Color = Color3.fromRGB(65, 205, 220)
    cardStroke.Thickness = 1
    cardStroke.Transparency = 0.35
    cardStroke.Parent = signalCard
    local cardTitle = Instance.new("TextLabel")
    cardTitle.Size = UDim2.new(1, -20, 0, 18)
    cardTitle.Position = UDim2.fromOffset(10, 6)
    cardTitle.BackgroundTransparency = 1
    cardTitle.Font = Enum.Font.Code
    cardTitle.TextSize = 13
    cardTitle.TextColor3 = Color3.fromRGB(120, 225, 240)
    cardTitle.TextXAlignment = Enum.TextXAlignment.Left
    -- Child ZIndex must sit above the card frame (45), otherwise the labels
    -- render behind their own background and the card looks empty.
    cardTitle.ZIndex = 46
    cardTitle.Parent = signalCard
    local cardBody = Instance.new("TextLabel")
    cardBody.Position = UDim2.fromOffset(10, 24)
    cardBody.BackgroundTransparency = 1
    cardBody.Font = Enum.Font.Code
    cardBody.TextSize = 11
    cardBody.TextColor3 = Color3.fromRGB(190, 214, 230)
    cardBody.TextXAlignment = Enum.TextXAlignment.Left
    cardBody.TextYAlignment = Enum.TextYAlignment.Top
    cardBody.TextWrapped = true
    cardBody.ZIndex = 46
    cardBody.Parent = signalCard
    local function showSignalCard(node, frame)
        local inputs = {}
        for _, id in ipairs(NS.getClassIds(node.part)) do
            inputs[#inputs + 1] = tostring(id)
        end
        local outputs = {}
        for _, id in ipairs(node.outputSignalIds) do
            outputs[#outputs + 1] = tostring(id)
        end
        local inText = #inputs > 0 and table.concat(inputs, ", ") or "none"
        local outText = #outputs > 0 and table.concat(outputs, ", ") or "none"
        cardTitle.Text = node.part.Name
        cardBody.Text = "In   " .. inText .. "\nOut  " .. outText
        local lineCount = math.ceil(#inText / 30) + math.ceil(#outText / 30)
        local cardHeight = 34 + math.max(2, lineCount) * 14
        signalCard.Size = UDim2.fromOffset(210, cardHeight)
        cardBody.Size = UDim2.new(1, -20, 0, cardHeight - 30)
        local bounds = background.AbsolutePosition
        local limitX = bounds.X + background.AbsoluteSize.X - 218
        local limitY = bounds.Y + background.AbsoluteSize.Y - cardHeight - 8
        local left = frame.AbsolutePosition.X + frame.AbsoluteSize.X + 8
        local top = frame.AbsolutePosition.Y
        if left > limitX then
            left = frame.AbsolutePosition.X - 218
        end
        -- The graph can be queried before its first layout pass, when the
        -- window still reports a zero size; keep the clamp range valid.
        left = math.clamp(left, bounds.X + 8, math.max(bounds.X + 8, limitX))
        top = math.clamp(top, bounds.Y + 50, math.max(bounds.Y + 50, limitY))
        signalCard.Position = UDim2.fromOffset(left, top)
        signalCard.Visible = true
    end
    local function teleportToNode(node)
        local character = player.Character
        local root = character and character:FindFirstChild("HumanoidRootPart")
        if not root or not node.part then
            return
        end
        root.CFrame = node.part.CFrame * CFrame.new(0, 3, 5)
    end
    local signalCardNode
    -- Only a click on the empty canvas closes the card; node clicks leave it
    -- alone so the (i) button can toggle it without a race.
    content.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            signalCard.Visible = false
        end
    end)
    -- The fire section: a separate window that each node's F button opens. It
    -- reserves the lowest vacant id in 1-9999, gives a dropdown of the players
    -- in the server (the field still accepts a typed name), and sends HD
    -- Admin's ";signalas <player> <id>" command when Fire is pressed.
    local firingPlayerName = player.Name
    local tempSignalId
    local fireSourceName
    local fireFrame = Instance.new("Frame")
    fireFrame.Name = "FireNode"
    fireFrame.AnchorPoint = Vector2.new(0.5, 0.5)
    fireFrame.Position = UDim2.fromScale(0.5, 0.5)
    fireFrame.Size = UDim2.fromOffset(322, 224)
    fireFrame.BackgroundColor3 = Color3.fromRGB(26, 20, 38)
    fireFrame.BackgroundTransparency = 0.02
    fireFrame.BorderSizePixel = 0
    fireFrame.ZIndex = 70
    fireFrame.Visible = false
    fireFrame.Parent = screen
    local fireOutline = Instance.new("UIStroke")
    fireOutline.Color = Color3.fromRGB(190, 150, 255)
    fireOutline.Thickness = 2
    fireOutline.Transparency = 0.2
    fireOutline.Parent = fireFrame
    local fireHeader = Instance.new("Frame")
    fireHeader.Name = "FireHeader"
    fireHeader.Size = UDim2.new(1, 0, 0, 34)
    fireHeader.BackgroundColor3 = Color3.fromRGB(48, 32, 70)
    fireHeader.BorderSizePixel = 0
    fireHeader.ZIndex = 71
    fireHeader.Parent = fireFrame
    local fireTitle = Instance.new("TextLabel")
    fireTitle.Size = UDim2.new(1, -58, 0, 24)
    fireTitle.Position = UDim2.fromOffset(12, 5)
    fireTitle.BackgroundTransparency = 1
    fireTitle.Text = "Fire node"
    fireTitle.TextColor3 = Color3.new(1, 1, 1)
    fireTitle.Font = Enum.Font.Code
    fireTitle.TextSize = 18
    fireTitle.TextXAlignment = Enum.TextXAlignment.Left
    fireTitle.ZIndex = 72
    fireTitle.Parent = fireFrame
    local fireCloseButton = Instance.new("TextButton")
    fireCloseButton.Name = "FireClose"
    fireCloseButton.Size = UDim2.fromOffset(24, 24)
    fireCloseButton.Position = UDim2.new(1, -32, 0, 5)
    fireCloseButton.BackgroundColor3 = Color3.fromRGB(70, 46, 104)
    fireCloseButton.BorderSizePixel = 0
    fireCloseButton.Text = "×"
    fireCloseButton.TextColor3 = Color3.fromRGB(230, 220, 255)
    fireCloseButton.Font = Enum.Font.GothamBold
    fireCloseButton.TextSize = 14
    fireCloseButton.AutoButtonColor = false
    fireCloseButton.ZIndex = 73
    fireCloseButton.Parent = fireFrame
    local fireCloseCorner = Instance.new("UICorner")
    fireCloseCorner.CornerRadius = UDim.new(0, 5)
    fireCloseCorner.Parent = fireCloseButton
    fireCloseButton.MouseEnter:Connect(function()
        fireCloseButton.BackgroundColor3 = Color3.fromRGB(100, 68, 146)
    end)
    fireCloseButton.MouseLeave:Connect(function()
        fireCloseButton.BackgroundColor3 = Color3.fromRGB(70, 46, 104)
    end)
    local fireIdLabel = Instance.new("TextLabel")
    fireIdLabel.Name = "FireTempId"
    fireIdLabel.Position = UDim2.fromOffset(14, 42)
    fireIdLabel.Size = UDim2.new(1, -28, 0, 18)
    fireIdLabel.BackgroundTransparency = 1
    fireIdLabel.Font = Enum.Font.Code
    fireIdLabel.TextSize = 13
    fireIdLabel.TextColor3 = Color3.fromRGB(226, 214, 255)
    fireIdLabel.TextXAlignment = Enum.TextXAlignment.Left
    fireIdLabel.Text = "Temp id: none"
    fireIdLabel.ZIndex = 71
    fireIdLabel.Parent = fireFrame
    local firePlayerLabel = Instance.new("TextLabel")
    firePlayerLabel.Position = UDim2.fromOffset(14, 64)
    firePlayerLabel.Size = UDim2.new(1, -28, 0, 16)
    firePlayerLabel.BackgroundTransparency = 1
    firePlayerLabel.Font = Enum.Font.Gotham
    firePlayerLabel.TextSize = 11
    firePlayerLabel.TextColor3 = Color3.fromRGB(176, 164, 204)
    firePlayerLabel.TextXAlignment = Enum.TextXAlignment.Left
    firePlayerLabel.Text = "Firing player"
    firePlayerLabel.ZIndex = 71
    firePlayerLabel.Parent = fireFrame
    local fireDropdownField = Instance.new("Frame")
    fireDropdownField.Name = "FirePlayerField"
    fireDropdownField.Position = UDim2.fromOffset(14, 82)
    fireDropdownField.Size = UDim2.new(1, -28, 0, 30)
    fireDropdownField.BackgroundColor3 = Color3.fromRGB(34, 24, 50)
    fireDropdownField.BorderSizePixel = 0
    fireDropdownField.ZIndex = 71
    fireDropdownField.Parent = fireFrame
    local fireFieldCorner = Instance.new("UICorner")
    fireFieldCorner.CornerRadius = UDim.new(0, 5)
    fireFieldCorner.Parent = fireDropdownField
    local fireFieldStroke = Instance.new("UIStroke")
    fireFieldStroke.Color = Color3.fromRGB(92, 74, 128)
    fireFieldStroke.Thickness = 1
    fireFieldStroke.Transparency = 0.15
    fireFieldStroke.Parent = fireDropdownField
    local firePlayerBox = Instance.new("TextBox")
    firePlayerBox.Name = "FirePlayerBox"
    firePlayerBox.Position = UDim2.fromOffset(8, 2)
    firePlayerBox.Size = UDim2.new(1, -48, 0, 26)
    firePlayerBox.BackgroundTransparency = 1
    firePlayerBox.Text = firingPlayerName
    firePlayerBox.PlaceholderText = "Type a player name"
    firePlayerBox.PlaceholderColor3 = Color3.fromRGB(130, 116, 160)
    firePlayerBox.TextColor3 = Color3.fromRGB(240, 232, 255)
    firePlayerBox.Font = Enum.Font.Code
    firePlayerBox.TextSize = 13
    firePlayerBox.TextXAlignment = Enum.TextXAlignment.Left
    firePlayerBox.ClearTextOnFocus = false
    firePlayerBox.ZIndex = 72
    firePlayerBox.Parent = fireDropdownField
    local firePlayerDropdownButton = Instance.new("TextButton")
    firePlayerDropdownButton.Name = "FirePlayerDropdown"
    firePlayerDropdownButton.AnchorPoint = Vector2.new(1, 0)
    firePlayerDropdownButton.Position = UDim2.new(1, -2, 0, 2)
    firePlayerDropdownButton.Size = UDim2.fromOffset(28, 26)
    firePlayerDropdownButton.BackgroundColor3 = Color3.fromRGB(60, 46, 88)
    firePlayerDropdownButton.BorderSizePixel = 0
    firePlayerDropdownButton.Text = "▼"
    firePlayerDropdownButton.TextColor3 = Color3.fromRGB(232, 222, 255)
    firePlayerDropdownButton.Font = Enum.Font.GothamBold
    firePlayerDropdownButton.TextSize = 11
    firePlayerDropdownButton.AutoButtonColor = false
    firePlayerDropdownButton.ZIndex = 73
    firePlayerDropdownButton.Parent = fireDropdownField
    local fireDropdownCorner = Instance.new("UICorner")
    fireDropdownCorner.CornerRadius = UDim.new(0, 4)
    fireDropdownCorner.Parent = firePlayerDropdownButton
    firePlayerDropdownButton.MouseEnter:Connect(function()
        firePlayerDropdownButton.BackgroundColor3 = Color3.fromRGB(82, 64, 118)
    end)
    firePlayerDropdownButton.MouseLeave:Connect(function()
        firePlayerDropdownButton.BackgroundColor3 = Color3.fromRGB(60, 46, 88)
    end)
    local fireStatus = Instance.new("TextLabel")
    fireStatus.Name = "FireStatus"
    fireStatus.Position = UDim2.fromOffset(14, 120)
    fireStatus.Size = UDim2.new(1, -28, 0, 42)
    fireStatus.BackgroundTransparency = 1
    fireStatus.Font = Enum.Font.Code
    fireStatus.TextSize = 12
    fireStatus.TextColor3 = Color3.fromRGB(214, 200, 255)
    fireStatus.TextXAlignment = Enum.TextXAlignment.Left
    fireStatus.TextWrapped = true
    fireStatus.TextYAlignment = Enum.TextYAlignment.Top
    fireStatus.Text = "No temporary id yet."
    fireStatus.ZIndex = 71
    fireStatus.Parent = fireFrame
    local fireActionButton = Instance.new("TextButton")
    fireActionButton.Name = "FireCommandButton"
    fireActionButton.Position = UDim2.fromOffset(14, 172)
    fireActionButton.Size = UDim2.new(1, -28, 0, 38)
    fireActionButton.BackgroundColor3 = Color3.fromRGB(92, 60, 140)
    fireActionButton.BorderSizePixel = 0
    fireActionButton.Text = "Fire ;signalas"
    fireActionButton.TextColor3 = Color3.fromRGB(244, 236, 255)
    fireActionButton.Font = Enum.Font.GothamBold
    fireActionButton.TextSize = 13
    fireActionButton.AutoButtonColor = false
    fireActionButton.ZIndex = 71
    fireActionButton.Parent = fireFrame
    local fireActionCorner = Instance.new("UICorner")
    fireActionCorner.CornerRadius = UDim.new(0, 6)
    fireActionCorner.Parent = fireActionButton
    local fireActionStroke = Instance.new("UIStroke")
    fireActionStroke.Color = Color3.fromRGB(190, 150, 255)
    fireActionStroke.Thickness = 1
    fireActionStroke.Transparency = 0.3
    fireActionStroke.Parent = fireActionButton
    fireActionButton.MouseEnter:Connect(function()
        fireActionButton.BackgroundColor3 = Color3.fromRGB(124, 84, 180)
    end)
    fireActionButton.MouseLeave:Connect(function()
        fireActionButton.BackgroundColor3 = Color3.fromRGB(92, 60, 140)
    end)
    local fireDropdownList
    local function closeFireDropdown()
        if fireDropdownList then
            fireDropdownList:Destroy()
            fireDropdownList = nil
        end
    end
    local function fireStatusText(text, colour)
        fireStatus.Text = text
        fireStatus.TextColor3 = colour or Color3.fromRGB(214, 200, 255)
    end
    local function setFiringPlayer(name)
        if type(name) ~= "string" then
            return
        end
        local trimmed = string.match(name, "^%s*(.-)%s*$")
        if trimmed == "" then
            trimmed = player.Name
        end
        firingPlayerName = trimmed
        if firePlayerBox and firePlayerBox.Text ~= trimmed then
            firePlayerBox.Text = trimmed
        end
    end
    local function fireReadyText()
        if tempSignalId then
            return ("Ready: ;signalas %s %d"):format(firingPlayerName, tempSignalId)
        end
        return "No vacant id in 1-9999."
    end
    local function serverPlayerNames()
        local names, seen = {}, {}
        local ok, list = pcall(function()
            return Players:GetPlayers()
        end)
        if ok and type(list) == "table" then
            for _, other in ipairs(list) do
                local name = other and other.Name
                if type(name) == "string" and name ~= "" and not seen[name] then
                    seen[name] = true
                    names[#names + 1] = name
                end
            end
        end
        if not seen[player.Name] then
            names[#names + 1] = player.Name
        end
        table.sort(names, function(a, b)
            if a == player.Name then
                return true
            end
            if b == player.Name then
                return false
            end
            return string.lower(a) < string.lower(b)
        end)
        return names
    end
    local function openFireDropdown()
        closeFireDropdown()
        local names = serverPlayerNames()
        local rowStep = 28
        local listHeight = math.min(#names, 5) * rowStep + 8
        local list = Instance.new("ScrollingFrame")
        list.Name = "FirePlayerList"
        list.Position = UDim2.fromOffset(14, 116)
        list.Size = UDim2.fromOffset(294, listHeight)
        list.BackgroundColor3 = Color3.fromRGB(16, 20, 29)
        list.BackgroundTransparency = 0.02
        list.BorderSizePixel = 0
        list.ScrollBarThickness = 5
        list.ScrollBarImageColor3 = Color3.fromRGB(90, 105, 130)
        list.AutomaticCanvasSize = Enum.AutomaticSize.Y
        list.CanvasSize = UDim2.fromOffset(0, 0)
        list.ClipsDescendants = true
        list.ZIndex = 76
        list.Parent = fireFrame
        local listCorner = Instance.new("UICorner")
        listCorner.CornerRadius = UDim.new(0, 6)
        listCorner.Parent = list
        local listStroke = Instance.new("UIStroke")
        listStroke.Color = Color3.fromRGB(110, 90, 150)
        listStroke.Thickness = 1
        listStroke.Transparency = 0.1
        listStroke.Parent = list
        for index, name in ipairs(names) do
            local chosen = name == firingPlayerName
            local baseColor = chosen and Color3.fromRGB(58, 76, 108) or Color3.fromRGB(26, 31, 43)
            local row = Instance.new("TextButton")
            row.Name = "FirePlayerOption"
            row.Size = UDim2.new(1, -8, 0, rowStep - 2)
            row.Position = UDim2.fromOffset(4, (index - 1) * rowStep + 4)
            row.BackgroundColor3 = baseColor
            row.BorderSizePixel = 0
            row.Text = name == player.Name and (name .. " (you)") or name
            row.TextColor3 = chosen and Color3.new(1, 1, 1) or Color3.fromRGB(220, 228, 242)
            row.Font = Enum.Font.Code
            row.TextSize = 13
            row.TextXAlignment = Enum.TextXAlignment.Left
            row.AutoButtonColor = false
            row.ZIndex = 77
            row.Parent = list
            local rowCorner = Instance.new("UICorner")
            rowCorner.CornerRadius = UDim.new(0, 4)
            rowCorner.Parent = row
            row.MouseEnter:Connect(function()
                row.BackgroundColor3 = Color3.fromRGB(46, 62, 88)
            end)
            row.MouseLeave:Connect(function()
                row.BackgroundColor3 = baseColor
            end)
            row.Activated:Connect(function()
                setFiringPlayer(name)
                closeFireDropdown()
                if fireFrame.Visible and tempSignalId then
                    fireStatusText(fireReadyText())
                end
            end)
        end
        fireDropdownList = list
    end
    local function refreshFireNode()
        if tempSignalId then
            if fireSourceName then
                fireIdLabel.Text = ("Signal id: %d (%s)"):format(tempSignalId, fireSourceName)
            else
                fireIdLabel.Text = ("Temp id: %d (vacant)"):format(tempSignalId)
            end
        else
            fireIdLabel.Text = "Signal id: none (1-9999 full)"
        end
        fireFrame.Visible = true
    end
    local function showFireNode()
        refreshFireNode()
        if tempSignalId then
            fireStatusText(fireReadyText())
        else
            fireStatusText("No vacant id in 1-9999.", Color3.fromRGB(255, 170, 150))
        end
    end
    -- A window and an id go together: closing the window releases the id, so
    -- the temp id never outlives the node that owns it and never blocks a later
    -- fire node.
    local function clearFireNode()
        closeFireDropdown()
        fireFrame.Visible = false
        tempSignalId = nil
        fireSourceName = nil
    end
    local function fireTempNode()
        if not tempSignalId then
            tempSignalId = NS.nextVacantSignalId(graphNodes, parts)
        end
        refreshFireNode()
        if not tempSignalId then
            fireStatusText("No vacant id in 1-9999.", Color3.fromRGB(255, 170, 150))
            return nil, fireStatus.Text
        end
        setFiringPlayer(firePlayerBox.Text)
        local command = (";signalas %s %d"):format(firingPlayerName, tempSignalId)
        local _, err
        if type(NS.hdInvoke) == "function" then
            local rankId, _, rankReason = NS.getLocalRank()
            if not rankId then
                err = "not sent, you do not have the rank here (" .. tostring(rankReason) .. ")"
            else
                _, err = NS.hdInvoke("RequestCommand", command)
            end
        else
            err = "HD Admin helper is missing"
        end
        if err then
            fireStatusText("Failed: " .. tostring(err), Color3.fromRGB(255, 170, 150))
        else
            fireStatusText("Sent " .. command, Color3.fromRGB(160, 255, 190))
        end
        return tempSignalId, fireStatus.Text, firingPlayerName, command
    end
    local function openFireSection(node)
        if node ~= nil then
            local inputId
            if node.part then
                for _, id in ipairs(NS.getClassIds(node.part)) do
                    local number = NS.classIdNumber(id)
                    if number then
                        inputId = number
                        break
                    end
                end
            end
            if inputId then
                tempSignalId = inputId
                fireSourceName = node.part.Name
            else
                tempSignalId = nil
                fireSourceName = nil
            end
        end
        if tempSignalId == nil then
            tempSignalId = NS.nextVacantSignalId(graphNodes, parts)
            fireSourceName = nil
        end
        showFireNode()
    end
    local function pointerInFireWindow()
        if not fireFrame or not fireFrame.Visible then
            return false
        end
        local mouse = UserInputService:GetMouseLocation()
        local topLeft, size = fireFrame.AbsolutePosition, fireFrame.AbsoluteSize
        return mouse.X >= topLeft.X and mouse.X <= topLeft.X + size.X
            and mouse.Y >= topLeft.Y and mouse.Y <= topLeft.Y + size.Y
    end
    fireActionButton.Activated:Connect(function()
        fireTempNode()
    end)
    fireCloseButton.Activated:Connect(clearFireNode)
    firePlayerDropdownButton.Activated:Connect(function()
        if fireDropdownList then
            closeFireDropdown()
        else
            openFireDropdown()
        end
    end)
    firePlayerBox:GetPropertyChangedSignal("Text"):Connect(function()
        closeFireDropdown()
        local trimmed = string.match(firePlayerBox.Text, "^%s*(.-)%s*$")
        if trimmed ~= "" then
            firingPlayerName = trimmed
        end
        if fireFrame.Visible and tempSignalId then
            fireStatusText(fireReadyText())
        end
    end)
    firePlayerBox.FocusLost:Connect(function()
        setFiringPlayer(firePlayerBox.Text)
        if fireFrame.Visible and tempSignalId then
            fireStatusText(fireReadyText())
        end
    end)
    local nodeEditorPanel
    local wirePick
    local function pointerInNodeEditor()
        if not nodeEditorPanel or not nodeEditorPanel.Parent then
            return false
        end
        local mouse = UserInputService:GetMouseLocation()
        local topLeft, size = nodeEditorPanel.AbsolutePosition, nodeEditorPanel.AbsoluteSize
        return mouse.X >= topLeft.X and mouse.X <= topLeft.X + size.X
            and mouse.Y >= topLeft.Y and mouse.Y <= topLeft.Y + size.Y
    end
    writeNodeInputs = function(part, ids)
        local list = {}
        for _, id in ipairs(ids) do
            list[#list + 1] = tonumber(id) or id
        end
        local ok, json = pcall(function()
            return HttpService:JSONEncode(list)
        end)
        if not ok then
            return false, "could not encode input ids"
        end
        if #list == 0 then
            part:SetAttribute("ClassId", nil)
        else
            part:SetAttribute("ClassId", json)
        end
        -- Sync applied ClassIds to server via Building Tools.
        local player = game:GetService("Players").LocalPlayer
        local character = player and player.Character
        local tool = character and character:FindFirstChild("Building Tools")
        if not tool then
            local backpack = player and player:FindFirstChildOfClass("Backpack")
            tool = backpack and backpack:FindFirstChild("Building Tools")
        end
        local syncAPI = tool and tool:FindFirstChild("SyncAPI")
        local Event = syncAPI and syncAPI:FindFirstChild("ServerEndpoint")
        if Event and Event:IsA("RemoteFunction") then
            -- Build one SyncConfigure entry per ClassId, matching the model
            -- import format (additive, one entry per id).
            local entries = {}
            for _, id in ipairs(list) do
                local num = tonumber(id)
                if num then
                    entries[#entries + 1] = { Part = part, ClassId = math.floor(num) }
                end
            end
            if #entries > 0 then
                local syncOk, syncErr = pcall(function()
                    Event:InvokeServer("SyncConfigure", entries)
                end)
                if not syncOk then
                    warn("[sync] SyncConfigure failed: " .. tostring(syncErr))
                end
            else
                -- No ClassIds to apply: clear via the established RemoveClassId
                -- path so the server-side set matches the client.
                local syncOk, syncErr = pcall(function()
                    Event:InvokeServer("SyncConfigure", {
                        { Part = part, RemoveClassId = 2 }
                    })
                end)
                if not syncOk then
                    warn("[sync] SyncConfigure clear failed: " .. tostring(syncErr))
                end
            end
        else
            warn("[sync] Building Tools endpoint not found")
        end
        return true
    end
    writeNodeData = function(part, data)
        local inserted = NS.getInserted(part)
        if not inserted or not inserted:IsA("StringValue") then
            return false, "block has no Inserted payload"
        end
        local ok, json = pcall(function()
            return HttpService:JSONEncode(data)
        end)
        if not ok then
            return false, "could not encode node data"
        end
        inserted.Value = json
        if type(data) == "table" and tonumber(data[1]) == 101 and type(data[2]) == "string" then
            local okRemote, errRemote = pcall(function()
                local Event = game:GetService("ReplicatedStorage").HDAdminClient.Signals.SSConfigure
                -- sync CommandExecutor input
                Event:InvokeServer({
                    Instance = inserted,
                    Mode = "Set",
                    Value = data[2],
                    Position = 2
                })
            end)
            if not okRemote then
                warn("[sync] SSConfigure failed: " .. tostring(errRemote))
            end
        end
        return true
    end
    local function setWirePick(node)
        if wirePick and wirePick._outline then
            wirePick._outline.Color = Color3.fromRGB(225, 235, 255)
        end
        wirePick = node
        if wirePick and wirePick._outline then
            wirePick._outline.Color = Color3.fromRGB(255, 210, 120)
        end
    end
    local function wireNodeTo(target)
        if not graphEditMode then
            return
        end
        local allowedNow, reasonNow = NS.hasBuildAccess()
        if not allowedNow then
            showEditToast("Editing is locked: needs btools or Admin rank or higher (" .. tostring(reasonNow) .. ").", false)
            return
        end
        if wirePick == nil then
            if type(target.outputSignalIds) ~= "table" or #target.outputSignalIds == 0 then
                showEditToast("Wire: " .. target.part.Name .. " sends no signal to wire from.", false)
                return
            end
            setWirePick(target)
            showEditToast(("Wire: picked %s (output %s). Press W on the target node; press W on %s again to cancel."):format(
                target.part.Name, tostring(target.outputSignalIds[1]), target.part.Name), true)
            return
        end
        if wirePick == target then
            setWirePick(nil)
            showEditToast("Wire cancelled.", true)
            return
        end
        local source = wirePick
        setWirePick(nil)
        local signalId = source.outputSignalIds and source.outputSignalIds[1]
        if signalId == nil then
            showEditToast("Wire: " .. source.part.Name .. " sends no signal.", false)
            return
        end
        local ids = {}
        local exists = false
        for _, id in ipairs(NS.getClassIds(target.part)) do
            if NS.signalKey(id) == NS.signalKey(signalId) then
                exists = true
            end
            ids[#ids + 1] = id
        end
        if exists then
            showEditToast("Wire: " .. target.part.Name .. " already listens to " .. tostring(signalId) .. ".", false)
            return
        end
        ids[#ids + 1] = signalId
        local inputOk, inputErr = writeNodeInputs(target.part, ids)
        if not inputOk then
            showEditToast("Wire failed: " .. tostring(inputErr), false)
            return
        end
        showEditToast(("Wire: %s (signal %s) now feeds %s."):format(source.part.Name, tostring(signalId), target.part.Name), true)
        refreshLogicGraph()
    end
    local function openNodeEditor(node)
        local allowedNow, reasonNow = NS.hasBuildAccess()
        if not allowedNow then
            showEditToast("Editing is locked: needs btools or Admin rank or higher (" .. tostring(reasonNow) .. ").", false)
            return
        end
        if nodeEditorPanel then
            nodeEditorPanel:Destroy()
            nodeEditorPanel = nil
        end
        local opcode = tonumber(node.data[1])
        local panel = Instance.new("Frame")
        nodeEditorPanel = panel
        panel.Name = "NodeEditor"
        panel.AnchorPoint = Vector2.new(0.5, 0.5)
        panel.Position = UDim2.fromScale(0.5, 0.5)
        local panelHeight = 40 + (opcode == 101 and 92 or 0) + 58 + 118 + 76
        panel.Size = UDim2.fromOffset(460, panelHeight)
        panel.BackgroundColor3 = Color3.fromRGB(24, 29, 41)
        panel.BackgroundTransparency = 0.02
        panel.BorderSizePixel = 0
        panel.ZIndex = 80
        panel.Parent = screen
        local panelCorner = Instance.new("UICorner")
        panelCorner.CornerRadius = UDim.new(0, 8)
        panelCorner.Parent = panel
        local panelStroke = Instance.new("UIStroke")
        panelStroke.Color = Color3.fromRGB(70, 82, 105)
        panelStroke.Thickness = 1
        panelStroke.Transparency = 0.1
        panelStroke.Parent = panel
        local panelTitle = Instance.new("TextLabel")
        panelTitle.Size = UDim2.new(1, -28, 0, 22)
        panelTitle.Position = UDim2.fromOffset(14, 10)
        panelTitle.BackgroundTransparency = 1
        panelTitle.Text = "Edit " .. node.part.Name
        panelTitle.TextColor3 = Color3.fromRGB(235, 240, 250)
        panelTitle.Font = Enum.Font.GothamBold
        panelTitle.TextSize = 14
        panelTitle.TextXAlignment = Enum.TextXAlignment.Left
        panelTitle.TextTruncate = Enum.TextTruncate.AtEnd
        panelTitle.ZIndex = 81
        panelTitle.Parent = panel
        local function addFieldLabel(text, offsetY)
            local label = Instance.new("TextLabel")
            label.Size = UDim2.new(1, -28, 0, 16)
            label.Position = UDim2.fromOffset(14, offsetY)
            label.BackgroundTransparency = 1
            label.Text = text
            label.TextColor3 = Color3.fromRGB(170, 186, 210)
            label.Font = Enum.Font.Gotham
            label.TextSize = 11
            label.TextXAlignment = Enum.TextXAlignment.Left
            label.ZIndex = 81
            label.Parent = panel
            return label
        end
        local function addBox(text, offsetY, height, multiline)
            local box = Instance.new("TextBox")
            box.Position = UDim2.fromOffset(14, offsetY)
            box.Size = UDim2.new(1, -28, 0, height)
            box.BackgroundColor3 = Color3.fromRGB(16, 20, 29)
            box.BorderSizePixel = 0
            box.Text = text
            box.TextColor3 = Color3.fromRGB(232, 238, 250)
            box.PlaceholderColor3 = Color3.fromRGB(118, 130, 152)
            box.Font = Enum.Font.Code
            box.TextSize = 13
            box.TextXAlignment = Enum.TextXAlignment.Left
            box.TextYAlignment = Enum.TextYAlignment.Top
            box.ClearTextOnFocus = false
            if multiline then
                box.MultiLine = true
                box.TextWrapped = true
            end
            box.ZIndex = 81
            box.Parent = panel
            local boxCorner = Instance.new("UICorner")
            boxCorner.CornerRadius = UDim.new(0, 5)
            boxCorner.Parent = box
            local boxStroke = Instance.new("UIStroke")
            boxStroke.Color = Color3.fromRGB(70, 82, 105)
            boxStroke.Thickness = 1
            boxStroke.Transparency = 0.2
            boxStroke.Parent = box
            return box
        end
        local y = 40
        local commandBox
        if opcode == 101 then
            addFieldLabel("Command text", y)
            y += 20
            commandBox = addBox(type(node.data[2]) == "string" and node.data[2] or "", y, 60, true)
            y += 72
        end
        addFieldLabel("Input signal ids (wiring, comma separated)", y)
        y += 20
        local inputsBox = addBox(table.concat(NS.getClassIds(node.part), ", "), y, 28, false)
        y += 38
        addFieldLabel("Data JSON (block payload)", y)
        y += 20
        local encodeOk, dataText = pcall(function()
            return HttpService:JSONEncode(node.data)
        end)
        local dataBox = addBox(encodeOk and type(dataText) == "string" and dataText or "[]", y, 106, true)
        local status = Instance.new("TextLabel")
        status.Size = UDim2.new(1, -28, 0, 18)
        status.Position = UDim2.new(0, 14, 1, -62)
        status.BackgroundTransparency = 1
        status.Text = ""
        status.TextColor3 = Color3.fromRGB(180, 245, 205)
        status.Font = Enum.Font.Gotham
        status.TextSize = 11
        status.TextXAlignment = Enum.TextXAlignment.Left
        status.TextTruncate = Enum.TextTruncate.AtEnd
        status.ZIndex = 81
        status.Parent = panel
        local function setEditorStatus(text, ok)
            status.Text = text
            status.TextColor3 = ok == false and Color3.fromRGB(255, 186, 150) or Color3.fromRGB(180, 245, 205)
        end
        local function addPanelButton(text, offsetX, width, callback)
            local button = Instance.new("TextButton")
            button.Size = UDim2.fromOffset(width, 28)
            button.Position = UDim2.new(1, offsetX, 1, -40)
            button.BackgroundColor3 = Color3.fromRGB(34, 42, 58)
            button.BorderSizePixel = 0
            button.Text = text
            button.TextColor3 = Color3.fromRGB(220, 228, 242)
            button.Font = Enum.Font.Gotham
            button.TextSize = 12
            button.AutoButtonColor = false
            button.ZIndex = 81
            button.Parent = panel
            local corner = Instance.new("UICorner")
            corner.CornerRadius = UDim.new(0, 4)
            corner.Parent = button
            button.MouseEnter:Connect(function()
                button.BackgroundColor3 = Color3.fromRGB(46, 60, 84)
            end)
            button.MouseLeave:Connect(function()
                button.BackgroundColor3 = Color3.fromRGB(34, 42, 58)
            end)
            button.Activated:Connect(callback)
            return button
        end
        addPanelButton("Cancel", -70, 56, function()
            panel:Destroy()
            nodeEditorPanel = nil
        end)
        addPanelButton("Clear inputs", -156, 80, function()
            inputsBox.Text = ""
            setEditorStatus("Box cleared; press Save to remove every input wire from this block.", true)
        end)
        addPanelButton("Undo", -346, 64, function()
            if #graphUndoStack == 0 then
                setEditorStatus("Nothing to undo.", false)
                return
            end
            graphRedoStack[#graphRedoStack + 1] = {
                part = node.part,
                classId = node.part:GetAttribute("ClassId"),
                inserted = (function()
                    local inserted = NS.getInserted(node.part)
                    return inserted and inserted:IsA("StringValue") and inserted.Value or nil
                end)(),
            }
            local state = table.remove(graphUndoStack)
            if state.classId == nil then
                state.part:SetAttribute("ClassId", nil)
            else
                state.part:SetAttribute("ClassId", state.classId)
            end
            local inserted = NS.getInserted(state.part)
            if inserted and inserted:IsA("StringValue") and state.inserted ~= nil then
                inserted.Value = state.inserted
            end
            panel:Destroy()
            nodeEditorPanel = nil
            showEditToast("Undo applied to " .. node.part.Name .. "; graph refreshed.", true)
            refreshLogicGraph()
        end)
        addPanelButton("Redo", -412, 56, function()
            if #graphRedoStack == 0 then
                setEditorStatus("Nothing to redo.", false)
                return
            end
            graphUndoStack[#graphUndoStack + 1] = {
                part = node.part,
                classId = node.part:GetAttribute("ClassId"),
                inserted = (function()
                    local inserted = NS.getInserted(node.part)
                    return inserted and inserted:IsA("StringValue") and inserted.Value or nil
                end)(),
            }
            local state = table.remove(graphRedoStack)
            if state.classId == nil then
                state.part:SetAttribute("ClassId", nil)
            else
                state.part:SetAttribute("ClassId", state.classId)
            end
            local inserted = NS.getInserted(state.part)
            if inserted and inserted:IsA("StringValue") and state.inserted ~= nil then
                inserted.Value = state.inserted
            end
            panel:Destroy()
            nodeEditorPanel = nil
            showEditToast("Redo applied to " .. node.part.Name .. "; graph refreshed.", true)
            refreshLogicGraph()
        end)
        addPanelButton("Save", -224, 62, function()
            local okNow, reasonNow = NS.hasBuildAccess()
            if not okNow then
                setEditorStatus("Locked: " .. tostring(reasonNow), false)
                return
            end
            -- Push the current state onto the undo stack before overwriting it.
            graphUndoStack[#graphUndoStack + 1] = {
                part = node.part,
                classId = node.part:GetAttribute("ClassId"),
                inserted = (function()
                    local inserted = NS.getInserted(node.part)
                    return inserted and inserted:IsA("StringValue") and inserted.Value or nil
                end)(),
            }
            graphRedoStack = {}
            local decodeOk, data = pcall(function()
                return HttpService:JSONDecode(dataBox.Text)
            end)
            if not decodeOk or type(data) ~= "table" then
                setEditorStatus("Data JSON must decode to a JSON array, for example [101,\";speed me 50\"].", false)
                return
            end
            local originalCommand = type(node.data[2]) == "string" and node.data[2] or ""
            if commandBox and tonumber(node.data[1]) == 101 and commandBox.Text ~= originalCommand then
                data[2] = commandBox.Text
            end
            local ids = {}
            for token in inputsBox.Text:gmatch("%d+") do
                ids[#ids + 1] = token
            end
            local inputOk, inputErr = writeNodeInputs(node.part, ids)
            if not inputOk then
                setEditorStatus("Inputs: " .. tostring(inputErr), false)
                return
            end
            local dataOk, dataErr = writeNodeData(node.part, data)
            if not dataOk then
                setEditorStatus("Data: " .. tostring(dataErr), false)
                return
            end
            panel:Destroy()
            nodeEditorPanel = nil
            showEditToast("Saved " .. node.part.Name .. "; graph refreshed.", true)
            refreshLogicGraph()
        end)
        addPanelButton("Reset", -280, 56, function()
            if commandBox and tonumber(node.data[1]) == 101 then
                commandBox.Text = type(node.data[2]) == "string" and node.data[2] or ""
            end
            inputsBox.Text = table.concat(NS.getClassIds(node.part), ", ")
            local resetEncodeOk, resetDataText = pcall(function()
                return HttpService:JSONEncode(node.data)
            end)
            if resetEncodeOk and type(resetDataText) == "string" then
                dataBox.Text = resetDataText
            end
            setEditorStatus("Boxes reset to the block's current data.", true)
        end)
    end
    for index, node in ipairs(graphNodes) do
        local nodeFrame = Instance.new("Frame")
        nodeFrame.AnchorPoint = Vector2.new(0.5, 0.5)
        local snapX = positions[index].x
        local snapY = positions[index].y
        if settings.graphSnapToGrid then
            snapX = math.floor(snapX / 20 + 0.5) * 20
            snapY = math.floor(snapY / 20 + 0.5) * 20
        end
        nodeFrame.Position = UDim2.fromOffset(snapX, snapY)
        nodeFrame.Size = UDim2.fromOffset(nodeWidth, nodeHeight)
        nodeFrame.BackgroundColor3 = COLORS[tonumber(node.data[1])] or Color3.fromRGB(55, 65, 85)
        nodeFrame.BackgroundTransparency = 0.04
        nodeFrame.BorderSizePixel = 0
        nodeFrame.ZIndex = 2
        nodeFrame.Parent = content
        local outline = Instance.new("UIStroke")
        outline.Color = Color3.fromRGB(225, 235, 255)
        outline.Transparency = 0.15
        outline.Thickness = 2
        outline.Parent = nodeFrame
        node._outline = outline
        local opcode = tonumber(node.data[1])
        local nameLabel = Instance.new("TextLabel")
        nameLabel.Size = UDim2.new(1, -10, 0, 24)
        nameLabel.Position = UDim2.fromOffset(5, 2)
        nameLabel.BackgroundTransparency = 1
        nameLabel.TextColor3 = Color3.new(1, 1, 1)
        nameLabel.TextTransparency = 0
        nameLabel.TextTruncate = Enum.TextTruncate.AtEnd
        nameLabel.TextStrokeColor3 = Color3.new(0, 0, 0)
        nameLabel.TextStrokeTransparency = 0
        nameLabel.Font = Enum.Font.Code
        nameLabel.TextSize = 18
        nameLabel.Text = opcode == 101 and "CommandExecutor" or node.part.Name
        -- The node frame is ZIndex 2, so a default-ZIndex label would render
        -- behind the frame's background and appear as a faint ghost.
        nameLabel.ZIndex = 3
        nameLabel.Parent = nodeFrame
        -- Quick actions in the top-right corner: (i) lists the node signal ids
        -- and TP drops the character next to the block in the world.
        local function makeNodeButton(text, offsetX, textSize)
            local button = Instance.new("TextButton")
            button.Size = UDim2.fromOffset(16, 16)
            button.Position = UDim2.new(1, offsetX, 0, 5)
            button.BackgroundColor3 = Color3.fromRGB(26, 33, 46)
            button.BackgroundTransparency = 0.15
            button.BorderSizePixel = 0
            button.Text = text
            button.TextColor3 = Color3.fromRGB(206, 220, 240)
            button.Font = Enum.Font.GothamBold
            button.TextSize = textSize
            button.AutoButtonColor = false
            button.ZIndex = 4
            button.Parent = nodeFrame
            local corner = Instance.new("UICorner")
            corner.CornerRadius = UDim.new(0, 4)
            corner.Parent = button
            local stroke = Instance.new("UIStroke")
            stroke.Color = Color3.fromRGB(120, 150, 190)
            stroke.Thickness = 1
            stroke.Transparency = 0.5
            stroke.Parent = button
            button.MouseEnter:Connect(function()
                button.BackgroundColor3 = Color3.fromRGB(48, 62, 88)
            end)
            button.MouseLeave:Connect(function()
                button.BackgroundColor3 = Color3.fromRGB(26, 33, 46)
            end)
            return button
        end
        -- Fire node button next to i: opens the fire node, where the firing
        -- player is chosen before Fire ;signalas sends the command.
        local fireNodeButton = makeNodeButton("F", -59, 9)
        fireNodeButton.Name = "NodeFire"
        fireNodeButton.Activated:Connect(function()
            openFireSection(node)
        end)
        local infoButton = makeNodeButton("i", -40, 11)
        infoButton.Name = "NodeInfo"
        infoButton.Activated:Connect(function()
            if signalCard.Visible and signalCardNode == nodeFrame then
                signalCard.Visible = false
            else
                signalCardNode = nodeFrame
                showSignalCard(node, nodeFrame)
            end
        end)
        local teleportButton = makeNodeButton("TP", -21, 8)
        teleportButton.Name = "NodeTeleport"
        teleportButton.Activated:Connect(function()
            teleportToNode(node)
        end)
        if graphEditMode then
            local editNodeButton = makeNodeButton("✎", -78, 11)
            editNodeButton.Name = "NodeEdit"
            editNodeButton.Activated:Connect(function()
                openNodeEditor(node)
            end)
            local wireNodeButton = makeNodeButton("W", -97, 9)
            wireNodeButton.Name = "NodeWire"
            wireNodeButton.Activated:Connect(function()
                wireNodeTo(node)
            end)
        end
        -- Any block that feeds at least one signal gets a details button, not
        -- just prompts and sequencers.
        local hasOutput = type(node.outputSignalIds) == "table" and #node.outputSignalIds > 0
        local hasDropdown = opcode == 7 or opcode == 103 or hasOutput
        local compactToggle = hasDropdown and opcode ~= 7 and opcode ~= 103
        -- Every block type gets its own dark "code" box so the payload reads
        -- consistently instead of only command/logic nodes having one.
        local detailBackground = Instance.new("Frame")
        detailBackground.Name = opcode == 101 and "CommandCodeBackground" or "LogicDetailBackground"
        detailBackground.Position = UDim2.fromOffset(5, 25)
        detailBackground.Size = UDim2.new(1, -10, 1, -30)
        detailBackground.BackgroundColor3 = Color3.fromRGB(5, 13, 11)
        detailBackground.BackgroundTransparency = 0.02
        detailBackground.BorderSizePixel = 0
        detailBackground.ZIndex = 2
        detailBackground.Parent = nodeFrame
        local detail = Instance.new("TextLabel")
        detail.Size = UDim2.new(1, -10, 1, -32)
        detail.Position = UDim2.fromOffset(5, 28)
        detail.BackgroundTransparency = 1
        detail.ZIndex = 3
        detail.TextColor3 = Color3.new(1, 1, 1)
        detail.TextWrapped = true
        detail.TextTruncate = Enum.TextTruncate.AtEnd
        detail.TextStrokeColor3 = Color3.new(0, 0, 0)
        detail.TextStrokeTransparency = 0
        detail.Font = Enum.Font.Code
        detail.TextSize = 13
        detail.RichText = true
        local detailText, detailLineCount = NS.formatGraphDetail(node.data)
        detail.Text = detailText
        if opcode == 101 then
            -- Commands read as code: start at the left margin so wrapped lines
            -- stack under each other instead of being centred line by line.
            detail.Position = UDim2.fromOffset(10, 28)
            detail.Size = UDim2.new(1, -20, 1, -34)
            detail.TextXAlignment = Enum.TextXAlignment.Left
        end
        detail.Parent = nodeFrame
        -- Long commands get a chevron that grows the node to show every line.
        local expandButton
        if opcode == 101 and (detailLineCount or 0) > 5 then
            expandButton = makeNodeButton("▼", graphEditMode and -116 or -78, 10)
            expandButton.Name = "NodeExpand"
            local expanded = false
            expandButton.Activated:Connect(function()
                expanded = not expanded
                local height = 100
                if expanded then
                    height = math.clamp(36 + (detailLineCount or 1) * 16, 100, 520)
                end
                nodeFrame.Size = UDim2.fromOffset(nodeWidth, height)
                nodeFrame.ZIndex = expanded and 40 or 2
                detailBackground.Size = UDim2.new(1, -10, 1, -30)
                detail.Size = UDim2.new(1, -20, 1, -34)
                detail.TextTruncate = expanded and Enum.TextTruncate.None
                    or Enum.TextTruncate.AtEnd
                expandButton.Text = expanded and "▲" or "▼"
            end)
        end
        if hasDropdown then
            local toggle = Instance.new("TextButton")
            toggle.Name = "DetailsDropdown"
            if compactToggle then
                -- Blocks that already print their payload keep it visible; the
                -- button shrinks to a corner chevron that opens the full list.
                detail.Size = UDim2.new(1, -46, 1, -32)
                detail.Position = UDim2.fromOffset(23, 28)
                toggle.Size = UDim2.fromOffset(18, 18)
                toggle.AnchorPoint = Vector2.new(1, 1)
                toggle.Position = UDim2.new(1, -5, 1, -5)
                toggle.TextSize = 12
                toggle.Text = "▼"
            else
                detail.Visible = false
                toggle.Size = UDim2.new(1, -10, 0, 28)
                toggle.Position = UDim2.fromOffset(5, 58)
                toggle.TextSize = 14
                toggle.Text = "Show details  ▼"
            end
            toggle.BackgroundColor3 = Color3.fromRGB(20, 24, 34)
            toggle.BackgroundTransparency = compactToggle and 0.1 or 0
            toggle.BorderSizePixel = 0
            toggle.TextColor3 = Color3.fromRGB(225, 235, 255)
            toggle.Font = Enum.Font.Code
            toggle.ZIndex = 4
            toggle.Parent = nodeFrame
            local items = {}
            if opcode == 103 then
                local steps = type(node.data[2]) == "table" and node.data[2] or {}
                for stepIndex, step in ipairs(steps) do
                    if type(step) == "table" then
                        items[#items + 1] = ("Step %d  •  %ss  →  signal %s")
                            :format(stepIndex, tostring(step[1] or 0), tostring(step[2] or 0))
                    else
                        items[#items + 1] = ("Step %d  •  %s"):format(stepIndex, tostring(step))
                    end
                end
                if #items == 0 then
                    items[1] = "No sequence steps"
                end
            elseif opcode == 7 then
                local labels = {"Prompt class", "Fire signal", "Action text", "Object text",
                    "Max distance", "Hold duration", "Cooldown", "Key"}
                for fieldIndex, label in ipairs(labels) do
                    items[#items + 1] = label .. ": " .. tostring(node.data[fieldIndex + 1] or "—")
                end
            elseif opcode == 200 then
                local buttons = type(node.data[3]) == "table" and node.data[3] or {}
                for buttonIndex, button in ipairs(buttons) do
                    if type(button) == "table" then
                        local label = tostring(button.t or ("Button " .. buttonIndex)):gsub("[\r\n]+", " ")
                        items[#items + 1] = ("Button %d  •  %s"):format(buttonIndex, label)
                        items[#items + 1] = ("Signal  •  %s"):format(button.sI ~= nil and tostring(button.sI) or "none")
                    end
                end
                if #items == 0 then
                    items[1] = "No GUI buttons"
                end
                items[#items + 1] = ("Outputs: %d"):format(#node.outputSignalIds)
            else
                -- Generic blocks: show the payload fields plus how many signals
                -- this block emits, so the button is informative on its own.
                if opcode == 101 and type(node.data[2]) == "string" then
                    local commandIndex = 0
                    for segment in node.data[2]:gmatch("[^;/]+") do
                        local command = segment:gsub("^%s+", ""):gsub("%s+$", "")
                        if command ~= "" then
                            commandIndex = commandIndex + 1
                            items[#items + 1] = ("Command %d  •  %s"):format(commandIndex, command)
                        end
                    end
                    if #items == 0 then
                        items[1] = "No commands"
                    end
                else
                    local parsed = tostring(parse(node.data))
                    local _, rest = parsed:match("^(.-):%s*(.*)$")
                    for chunk in tostring(rest or parsed):gmatch("%S+") do
                        local key, value = chunk:match("^(.-)=(.*)$")
                        if key then
                            items[#items + 1] = key .. ": " .. value
                        else
                            items[#items + 1] = "Value: " .. chunk
                        end
                    end
                end
                items[#items + 1] = ("Outputs: %d"):format(#node.outputSignalIds)
            end
            local dropdown = Instance.new("ScrollingFrame")
            dropdown.Name = "DetailsList"
            dropdown.Position = UDim2.fromOffset(positions[index].x - nodeWidth / 2, positions[index].y + 50)
            dropdown.Size = UDim2.fromOffset(nodeWidth, 132)
            dropdown.BackgroundColor3 = Color3.fromRGB(12, 14, 20)
            dropdown.BackgroundTransparency = 0.02
            dropdown.BorderSizePixel = 1
            dropdown.BorderColor3 = Color3.fromRGB(85, 100, 125)
            dropdown.ScrollBarThickness = 6
            dropdown.CanvasSize = UDim2.fromOffset(0, #items * 25 + 8)
            dropdown.Visible = false
            dropdown.ZIndex = 20
            dropdown.Parent = content
            for itemIndex, itemText in ipairs(items) do
                local item = Instance.new("TextLabel")
                item.Size = UDim2.new(1, -12, 0, 24)
                item.Position = UDim2.fromOffset(6, (itemIndex - 1) * 25 + 4)
                item.BackgroundColor3 = Color3.fromRGB(22, 26, 36)
                item.BackgroundTransparency = 0.12
                item.TextColor3 = Color3.fromRGB(225, 232, 245)
                item.TextXAlignment = Enum.TextXAlignment.Left
                item.TextTruncate = Enum.TextTruncate.AtEnd
                item.Font = Enum.Font.Code
                item.TextSize = 13
                item.RichText = true
                item.Text = NS.highlightDetailLine(itemText)
                item.ZIndex = 21
                item.Parent = dropdown
            end
            toggle.Activated:Connect(function()
                dropdown.Visible = not dropdown.Visible
                if compactToggle then
                    toggle.Text = dropdown.Visible and "▲" or "▼"
                else
                    toggle.Text = dropdown.Visible and "Hide details  ▲" or "Show details  ▼"
                end
            end)
        end
        -- Search runs on plain text: detail.Text is rich text, so a query like
        -- ";r" would otherwise never match a command broken up by <font> tags.
        -- Signals on either side of the block: what it emits and the ClassIds
        -- it listens to. "signal:..." in the search box matches this set.
        local signals = {}
        for _, id in ipairs(node.outputSignalIds) do
            signals[tostring(id)] = true
        end
        for _, id in ipairs(NS.getClassIds(node.part)) do
            signals[tostring(id)] = true
        end
        graphNodeEntries[#graphNodeEntries + 1] = {
            frame = nodeFrame,
            kind = nameLabel.Text,
            text = (nameLabel.Text .. " " .. tostring(parse(node.data))):lower(),
            signals = signals,
        }
    end
    local seenKind = {}
    for _, entry in ipairs(graphNodeEntries) do
        kindCounts[entry.kind] = (kindCounts[entry.kind] or 0) + 1
        if not seenKind[entry.kind] then
            seenKind[entry.kind] = true
            kindNames[#kindNames + 1] = entry.kind
        end
    end
    table.sort(kindNames)
    applyGraphFilter = function()
        local query = searchBox.Text:lower():gsub("^%s+", ""):gsub("%s+$", "")
        -- Optional "signal:a,b,c" prefix: keep only nodes that emit or listen to
        -- one of those signal ids, then match the rest as plain text.
        local signalIds = nil
        local textQuery = query
        local prefix, idList, rest = query:match("^(signal%s*:%s*)([%d%s,;]+)(.*)$")
        if prefix and idList:match("%d") then
            signalIds = {}
            for id in idList:gmatch("%d+") do
                signalIds[id] = true
            end
            textQuery = rest:gsub("^%s+", "")
        end
        local filterCount = 0
        for _ in pairs(selectedKinds) do
            filterCount = filterCount + 1
        end
        local matches = 0
        for _, entry in ipairs(graphNodeEntries) do
            local kindOk = filterCount == 0 or selectedKinds[entry.kind] == true
            local signalOk = true
            if signalIds then
                signalOk = false
                for id in pairs(signalIds) do
                    if entry.signals[id] then
                        signalOk = true
                        break
                    end
                end
            end
            local textOk = textQuery == "" or string.find(entry.text, textQuery, 1, true) ~= nil
            local visible = kindOk and signalOk and textOk
            entry.frame.Visible = visible
            if visible then
                matches = matches + 1
            end
        end
        graphFiltering = filterCount > 0 or query ~= ""
        updateGraphWireVisibility()
        title.Text = graphFiltering
            and ("Logic graph • %d/%d shown"):format(matches, #graphNodeEntries)
            or baseTitle
    end
    searchBox:GetPropertyChangedSignal("Text"):Connect(applyGraphFilter)
    searchBox.FocusLost:Connect(applyGraphFilter)
    if type(masInterpreter) == "table" then
        masInterpreter.setGraphFilter = function(kind, text)
            selectedKinds = {}
            if type(kind) == "table" then
                for _, value in ipairs(kind) do
                    if type(value) == "string" then
                        selectedKinds[value] = true
                    end
                end
            elseif type(kind) == "string" then
                selectedKinds[kind] = true
            end
            syncTypeButton()
            searchBox.Text = text or ""
            applyGraphFilter()
        end
        masInterpreter.openSearchHelp = openHelp
        -- Testing hook: open the vacant ClassId sub-window and return its text.
        masInterpreter.openVacantIds = function()
            if not vacantPanel then
                openVacantPanel()
            end
            return vacantBody and vacantBody.Text or "", vacantCount and vacantCount.Text or "",
                vacantPanel ~= nil
        end
        masInterpreter.closeVacantIds = closeVacantPanel
        -- Testing hooks: convert the open graph and open the Luau window.
        masInterpreter.graphToLuau = function()
            return NS.graphToLuau(graphNodes)
        end
        masInterpreter.openGraphLuau = function()
            if not luauPanel then
                openLuauPanel()
            end
            return luauSource or "", luauPanel ~= nil
        end
        -- Testing hooks: export and import the logic graph as a JSON snapshot.
        masInterpreter.exportGraphJson = function()
            if type(graphNodes) ~= "table" then
                return nil
            end
            return graphSnapshotToJson()
        end
        masInterpreter.openGraphImport = function()
            if graphImportPanel then
                closeGraphImportPanel()
            else
                openGraphImportPanel()
            end
            return graphImportPanel ~= nil
        end
        NS.openGraphImport = function()
            if graphImportPanel then
                closeGraphImportPanel()
            else
                openGraphImportPanel()
            end
            return graphImportPanel ~= nil
        end
        NS.exportGraphJson = function()
            if type(graphNodes) ~= "table" or #graphNodes == 0 then
                return nil
            end
            return graphSnapshotToJson()
        end
        masInterpreter.importGraphJson = function(json)
            local nodes, errorText = graphJsonToNodes(json)
            if not nodes then
                return false, tostring(errorText)
            end
            local applied, missing, failed = 0, 0, 0
            for _, node in ipairs(nodes) do
                local target = graphFindPartByPath(node.part)
                if target then
                    local okApply = applyGraphSnapshotNode(target, node)
                    if okApply then
                        applied += 1
                    else
                        failed += 1
                    end
                else
                    missing += 1
                end
            end
            if applied > 0 then
                graphPendingState = {
                    size = background.AbsoluteSize,
                    position = background.Position,
                    contentPosition = content.Position,
                    scale = scale.Scale,
                }
                NS.openLogicGraph()
            end
            return applied, missing, failed
        end
        -- Testing hook: open the fire section (optionally with a player and firing straight away).
        masInterpreter.openFireNode = function(fireNow, firingPlayer)
            if firingPlayer ~= nil then
                setFiringPlayer(tostring(firingPlayer))
            end
            if not fireFrame.Visible then
                openFireSection()
            end
            if fireNow then
                return fireTempNode()
            end
            return tempSignalId, fireStatus.Text, firingPlayerName
        end
        masInterpreter.setFirePlayer = function(name)
            setFiringPlayer(tostring(name))
            return firingPlayerName
        end
        -- Testing hook: open the signal card for a node index (1-based).
        masInterpreter.showNodeSignals = function(index)
            local node = graphNodes[index or 1]
            local entry = graphNodeEntries[index or 1]
            if node and entry then
                signalCardNode = entry.frame
                showSignalCard(node, entry.frame)
            end
        end
    end
    local dragging, dragStart, contentStart = false, nil, nil
    local movingWindow, resizingWindow = false, false
    local windowDragStart, windowStartCenter, resizeStart, resizeStartSize
    local miniPressPos
    local miniLogo = Instance.new("TextButton")
    miniLogo.Name = "MiniLogo"
    miniLogo.Text = "Logic graph"
    miniLogo.Visible = false
    miniLogo.AutoButtonColor = false
    miniLogo.BackgroundColor3 = Color3.fromRGB(30, 36, 50)
    miniLogo.BackgroundTransparency = 0
    miniLogo.BorderSizePixel = 0
    miniLogo.TextColor3 = Color3.new(1, 1, 1)
    miniLogo.Font = Enum.Font.GothamBold
    miniLogo.TextSize = 16
    miniLogo.Size = UDim2.new(1, 0, 1, 0)
    miniLogo.ZIndex = 5
    miniLogo.Parent = background
    miniLogo.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            movingWindow = true
            windowDragStart = input.Position
            windowStartCenter = background.AbsolutePosition + background.AbsoluteSize / 2
            miniPressPos = background.Position
        end
    end)
    miniLogo.Activated:Connect(function()
        if miniPressPos and background.Position ~= miniPressPos then
            miniPressPos = nil
            return
        end
        miniPressPos = nil
        expandWindow()
    end)
    header.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            local mouse = input.Position
            local closeTopLeft, closeSize = close.AbsolutePosition, close.AbsoluteSize
            local onClose = mouse.X >= closeTopLeft.X and mouse.X <= closeTopLeft.X + closeSize.X
                and mouse.Y >= closeTopLeft.Y and mouse.Y <= closeTopLeft.Y + closeSize.Y
            local refreshTopLeft, refreshSize = refresh.AbsolutePosition, refresh.AbsoluteSize
            local onRefresh = mouse.X >= refreshTopLeft.X and mouse.X <= refreshTopLeft.X + refreshSize.X
                and mouse.Y >= refreshTopLeft.Y and mouse.Y <= refreshTopLeft.Y + refreshSize.Y
            local searchTopLeft, searchSize = searchHolder.AbsolutePosition, searchHolder.AbsoluteSize
            local onSearch = mouse.X >= searchTopLeft.X and mouse.X <= searchTopLeft.X + searchSize.X
                and mouse.Y >= searchTopLeft.Y and mouse.Y <= searchTopLeft.Y + searchSize.Y
            local typeTopLeft, typeSize = typeButton.AbsolutePosition, typeButton.AbsoluteSize
            local onType = mouse.X >= typeTopLeft.X and mouse.X <= typeTopLeft.X + typeSize.X
                and mouse.Y >= typeTopLeft.Y and mouse.Y <= typeTopLeft.Y + typeSize.Y
            local vacantTopLeft, vacantSize = vacantButton.AbsolutePosition, vacantButton.AbsoluteSize
            local onVacant = mouse.X >= vacantTopLeft.X and mouse.X <= vacantTopLeft.X + vacantSize.X
                and mouse.Y >= vacantTopLeft.Y and mouse.Y <= vacantTopLeft.Y + vacantSize.Y
            local luauTopLeft, luauSize = luauButton.AbsolutePosition, luauButton.AbsoluteSize
            local onLuau = mouse.X >= luauTopLeft.X and mouse.X <= luauTopLeft.X + luauSize.X
                and mouse.Y >= luauTopLeft.Y and mouse.Y <= luauTopLeft.Y + luauSize.Y
            local minimizeTopLeft, minimizeSize = minimizeButton.AbsolutePosition, minimizeButton.AbsoluteSize
            local onMinimize = mouse.X >= minimizeTopLeft.X and mouse.X <= minimizeTopLeft.X + minimizeSize.X
                and mouse.Y >= minimizeTopLeft.Y and mouse.Y <= minimizeTopLeft.Y + minimizeSize.Y
            if not onClose and not onRefresh and not onSearch and not onType and not onVacant and not onLuau and not onMinimize then
                movingWindow = true
                windowDragStart = input.Position
                windowStartCenter = background.AbsolutePosition + background.AbsoluteSize / 2
            end
        end
    end)
    resizeGrip.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            resizingWindow = true
            resizeStart = input.Position
            resizeStartSize = background.AbsoluteSize
        end
    end)
    local inputBeganConnection = UserInputService.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            and not movingWindow and not resizingWindow then
            local mouse = UserInputService:GetMouseLocation()
            local topLeft, size = viewport.AbsolutePosition, viewport.AbsoluteSize
            if mouse.X >= topLeft.X and mouse.X <= topLeft.X + size.X
                and mouse.Y >= topLeft.Y and mouse.Y <= topLeft.Y + size.Y
                and not pointerInVacantPanel() and not pointerInFireWindow() and not pointerInLuauPanel() and not pointerInGraphJsonPanel() and not pointerInGraphImportPanel() and not pointerInNodeEditor() then
                dragging = true
                dragStart = input.Position
                contentStart = content.Position
            end
        end
    end)
    local inputChangedConnection = UserInputService.InputChanged:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseMovement and movingWindow then
            local delta = input.Position - windowDragStart
            local camera = workspace.CurrentCamera
            local viewportSize = camera and camera.ViewportSize or Vector2.new(1200, 800)
            local size = background.AbsoluteSize
            local targetX = math.clamp(windowStartCenter.X + delta.X, size.X / 2,
                math.max(size.X / 2, viewportSize.X - size.X / 2))
            local targetY = math.clamp(windowStartCenter.Y + delta.Y, size.Y / 2,
                math.max(size.Y / 2, viewportSize.Y - size.Y / 2))
            local currentCenter = background.AbsolutePosition + size / 2
            background.Position = background.Position
                + UDim2.fromOffset(targetX - currentCenter.X, targetY - currentCenter.Y)
        elseif input.UserInputType == Enum.UserInputType.MouseMovement and resizingWindow then
            local delta = input.Position - resizeStart
            local camera = workspace.CurrentCamera
            local viewportSize = camera and camera.ViewportSize or Vector2.new(1200, 800)
            local width = math.clamp(resizeStartSize.X + delta.X, 460, math.max(460, viewportSize.X - 24))
            local height = math.clamp(resizeStartSize.Y + delta.Y, 300, math.max(300, viewportSize.Y - 24))
            -- Keep the window's top-left corner anchored while the bottom-right
            -- grip moves. Measuring before/after avoids the ScreenGui inset offset.
            local before = background.AbsolutePosition
            background.Size = UDim2.fromOffset(width, height)
            local after = background.AbsolutePosition
            background.Position = background.Position + UDim2.fromOffset(before.X - after.X, before.Y - after.Y)
        elseif dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
            local delta = input.Position - dragStart
            content.Position = UDim2.fromOffset(contentStart.X.Offset + delta.X, contentStart.Y.Offset + delta.Y)
        elseif input.UserInputType == Enum.UserInputType.MouseWheel then
            local mouse = UserInputService:GetMouseLocation()
            local topLeft, size = viewport.AbsolutePosition, viewport.AbsoluteSize
            if mouse.X >= topLeft.X and mouse.X <= topLeft.X + size.X
                and mouse.Y >= topLeft.Y and mouse.Y <= topLeft.Y + size.Y
                and not pointerInVacantPanel() and not pointerInFireWindow() and not pointerInLuauPanel() and not pointerInGraphJsonPanel() and not pointerInGraphImportPanel() and not pointerInNodeEditor() then
                local oldScale = scale.Scale
                local newScale = math.clamp(oldScale * (input.Position.Z > 0 and 1.15 or 1 / 1.15), 0.08, 8)
                local cursorX, cursorY = mouse.X - topLeft.X, mouse.Y - topLeft.Y
                setGraphZoom(newScale, cursorX, cursorY)
            end
        end
    end)
    	local inputEndedConnection = UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = false
			movingWindow = false
			resizingWindow = false
		end
		if UserInputService.TouchEnabled and not UserInputService.MouseEnabled then
			if input.UserInputType == Enum.UserInputType.Touch then
				if dragging then
					dragging = false
					movingWindow = false
					resizingWindow = false
				end
			end
		end
	end)
    screen.Destroying:Connect(function()
        inputBeganConnection:Disconnect()
        inputChangedConnection:Disconnect()
        inputEndedConnection:Disconnect()
        constellationConnection:Disconnect()
        -- Restore the expanded rect before saving so a minimized close does not
        -- store the small strip as the window layout.
        if minimized then
            background.Size = lastExpandedSize
            background.Position = lastExpandedPos
        end
        -- A Refresh already carries its live rect in graphPendingState; skip the
        -- write in that path so refresh does not hammer the settings file.
        if settings.graphRememberLayout and not graphPendingState then
            local size = background.AbsoluteSize
            if size.X >= 1 and size.Y >= 1 then
                settings.graphLayout = {
                    width = math.floor(size.X),
                    height = math.floor(size.Y),
                    positionXScale = background.Position.X.Scale,
                    positionXOffset = background.Position.X.Offset,
                    positionYScale = background.Position.Y.Scale,
                    positionYOffset = background.Position.Y.Offset,
                    contentX = content.Position.X.Offset,
                    contentY = content.Position.Y.Offset,
                    scale = scale.Scale,
                }
                NS.saveSettings("Graph layout saved")
            end
        end
        if graphGui == screen then
            graphGui = nil
            graphCurrent = nil
        end
    end)
end
-- Rebuild the graph in place: keep the rect and camera, re-read the workspace.
function refreshLogicGraph()
    if not graphGui or not graphCurrent then
        NS.openLogicGraph()
        return
    end
    graphPendingState = {
        size = graphCurrent.background.Size,
        position = graphCurrent.background.Position,
        contentPosition = graphCurrent.content.Position,
        scale = graphCurrent.scale.Scale,
    }
    NS.openLogicGraph()
end
if IS_MAS then
    VisualsTab:CreateButton({Name = "Open logic graph", Callback = NS.openLogicGraph})
end
local maxRenderDistance = settings.renderDistance
local maxRendered = settings.maxRendered
function NS.getRenderOrigin()
    local camera = workspace.CurrentCamera
    if camera then
        return camera.CFrame.Position
    end
    local players = game:GetService("Players")
    local player = players.LocalPlayer
    local root = player and player.Character and player.Character:FindFirstChild("HumanoidRootPart")
    return root and root.Position or nil
end
-- Max-heap of the nearest candidates. Keeping only maxRendered entries turns
-- the old full sort (O(n log n)) into O(n log maxRendered), which matters when
-- thousands of blocks are within the render distance.
function NS.siftNearestHeap(heap, index, size)
    local item = heap[index]
    while true do
        local child = index * 2
        if child > size then
            break
        end
        if child < size and heap[child].distanceSquared < heap[child + 1].distanceSquared then
            child += 1
        end
        if item.distanceSquared >= heap[child].distanceSquared then
            break
        end
        heap[index] = heap[child]
        index = child
    end
    heap[index] = item
end
function NS.offerNearest(heap, size, limit, part, distanceSquared)
    if size < limit then
        size += 1
        -- Only the entries that make the heap need a table. Reusing one
        -- candidate table per scan would alias every heap slot, so clone here
        -- and mutate the root in place for replacements below.
        heap[size] = {part = part, distanceSquared = distanceSquared}
        local index = size
        while index > 1 do
            local parent = math.floor(index / 2)
            if heap[parent].distanceSquared >= heap[index].distanceSquared then
                break
            end
            heap[parent], heap[index] = heap[index], heap[parent]
            index = parent
        end
    elseif distanceSquared < heap[1].distanceSquared then
        heap[1].part = part
        heap[1].distanceSquared = distanceSquared
        NS.siftNearestHeap(heap, 1, size)
    end
    return size
end
local renderableParts = {}
function NS.getRenderableParts(allParts, dataByPart)
    local origin = NS.getRenderOrigin()
    local maxDistanceSquared = maxRenderDistance * maxRenderDistance
    local limit = math.floor(maxRendered)
    if limit <= 0 then
        return {}
    end
    local heap = {}
    local size = 0
    for _, part in ipairs(allParts) do
        if dataByPart[part] then
            local distanceSquared = 0
            if origin then
                -- Squared distance straight from the components. Avoid the
                -- temporary Vector3 subtraction per candidate: on a large build
                -- that is thousands of short-lived vectors per refresh.
                local position = part.Position
                local deltaX = position.X - origin.X
                local deltaY = position.Y - origin.Y
                local deltaZ = position.Z - origin.Z
                distanceSquared = deltaX * deltaX + deltaY * deltaY + deltaZ * deltaZ
            end
            if distanceSquared <= maxDistanceSquared then
                size = NS.offerNearest(heap, size, limit, part, distanceSquared)
            end
        end
    end
    if size > 1 then
        table.sort(heap, function(a, b)
            return a.distanceSquared < b.distanceSquared
        end)
    end
    local rendered = renderableParts
    table.clear(rendered)
    for index = 1, size do
        rendered[index] = heap[index].part
    end
    return rendered
end
local lastStats = {logicBlocks = 0, renderedBlocks = 0, wireCount = 0, byType = {}, dataVersion = -1, refreshMs = 0}
local wiresEnabled = settings.showWires
local guisEnabled = settings.showLabels
local sequencerWiresEnabled = settings.showSequencerWires
local visualsFrozen = false
function NS.updateStats()
    if not StatsTab then
        return
    end
    local values = {
        {"Logic blocks found", lastStats.logicBlocks},
        {"Blocks rendered", lastStats.renderedBlocks},
        {"Wire links", lastStats.wireCount},
        {"Refresh time", string.format("%.3f s", lastStats.refreshMs or 0)},
        {"Scan time", string.format("%.2f ms", (NS.perf and NS.perf.scanMs) or 0)},
        {"GetParts time", string.format("%.2f ms", (NS.perf and NS.perf.getPartsMs) or 0)},
        {"Wire sync time", string.format("%.2f ms", (NS.perf and NS.perf.wireSyncMs) or 0)},
        {"Wire loop tick", string.format("%.2f ms", (NS.perf and NS.perf.wireLoopMs) or 0)},
    }
    -- Labels are created once and updated in place: destroying and recreating
    -- them on every refresh made the stats panel flicker during a build.
    local breakdown = {}
    for key, count in pairs(lastStats.byType or {}) do
        breakdown[#breakdown + 1] = {key, count}
    end
    table.sort(breakdown, function(a, b)
        if a[2] == b[2] then
            return a[1] < b[1]
        end
        return a[2] > b[2]
    end)
    for index = 1, math.min(#breakdown, 8) do
        values[#values + 1] = {"  " .. breakdown[index][1], breakdown[index][2]}
    end
    local texts = statsRows.texts
    if not texts then
        texts = {}
        statsRows.texts = texts
    end
    for index, value in ipairs(values) do
        local text = value[1] .. ": " .. tostring(value[2])
        local row = statsRows[index]
        if row then
            if texts[index] ~= text then
                texts[index] = text
                row:Set(text)
            end
        else
            texts[index] = text
            statsRows[index] = StatsTab:CreateLabel(text)
        end
    end
    for index = #values + 1, #statsRows do
        if texts[index] ~= "" then
            texts[index] = ""
            statsRows[index]:Set("")
        end
    end
end
local cachedParts = nil
local partsDirty = true
local refreshDataByPart = setmetatable({}, {__mode = "k"})
local visualCache = setmetatable({}, {__mode = "k"})
local visualGeneration = 0
local lastWireSignature = nil
local lastWireCount = 0
local lastMassBuildAt = 0
function NS.getParts()
    -- DescendantRemoving marks partsDirty, so the cached list is trusted until
    -- a part is added or removed. The old fallback checked IsDescendantOf for
    -- every block on every refresh just to catch that same case.
    if partsDirty or not cachedParts then
        local scanStart = os.clock()
        cachedParts = NS.findAllBasePartsRecursive()
        NS.perf.scanMs = (os.clock() - scanStart) * 1000
        partsDirty = false
    end
    return cachedParts
end
local wirePieceCache = setmetatable({}, {__mode = "k"})
local wirePieces = {}
-- Stable id per instance: when a render slot swaps to a different block with
-- identical data, the signature must change or the old connectors stay behind.
local wirePartIds = setmetatable({}, {__mode = "k"})
local nextWirePartId = 0
function NS.wirePartId(part)
    local id = wirePartIds[part]
    if not id then
        nextWirePartId += 1
        id = nextWirePartId
        wirePartIds[part] = id
    end
    return id
end
function NS.wireSignature(parts, dataByPart, sequencerEnabled)
    local pieces = wirePieces
    table.clear(pieces)
    local infoByPart = NS.refreshInfoByPart
    local changed = false
    for _, part in ipairs(parts) do
        local data = dataByPart[part]
        if data then
            local info = infoByPart[part]
            local version, classId, name
            if info then
                version, classId, name = info.version, info.classId, info.name
            else
                local inserted = NS.getInserted(part)
                local insertedCache = inserted and decodedInsertedCache[inserted]
                version = insertedCache and insertedCache.version or 0
                classId = part:GetAttribute("ClassId")
                name = part.Name
            end
            local cached = wirePieceCache[part]
            local piece
            if cached and cached.version == version and cached.classId == classId and cached.name == name then
                piece = cached.piece
            else
                changed = true
                piece = NS.wirePartId(part) .. ":" .. name .. ":" .. tostring(data[1]) .. ":"
                    .. table.concat(NS.getClassIds(part), ",") .. ":"
                    .. table.concat(NS.getOutputSignalIds(data), ",")
                wirePieceCache[part] = {
                    version = version,
                    classId = classId,
                    name = name,
                    piece = piece,
                }
            end
            pieces[#pieces + 1] = piece
        end
    end
    -- Nothing changed in any piece: skip the sort and the join string.
    local state = NS.wireSigState
    local count = #pieces
    local seq = sequencerEnabled and true or false
    if not changed and count == state.count and seq == state.seq and state.signature then
        return state.signature
    end
    table.sort(pieces)
    local signature = (seq and "1" or "0") .. table.concat(pieces, ";")
    state.count = count
    state.seq = seq
    state.signature = signature
    return signature
end
function NS.setVisuals(wiresEnabled, guisEnabled, sequencerWiresEnabled)
    local refreshStart = os.clock()
    local getPartsStart = os.clock()
    local allParts = NS.getParts()
    NS.perf.getPartsMs = (os.clock() - getPartsStart) * 1000
    visualGeneration += 1
    local generation = visualGeneration
    local dataByPart = refreshDataByPart
    table.clear(dataByPart)
    -- Read each block's name, ClassId and data version once and share them
    -- between the label pass and the wire signature pass.
    local infoByPart = NS.refreshInfoByPart
    local logicCount = 0
    for _, part in ipairs(allParts) do
        local data = NS.getData(part)
        if data then
            dataByPart[part] = data
            local inserted = NS.getInserted(part)
            local insertedCache = inserted and decodedInsertedCache[inserted]
            local info = infoByPart[part]
            if not info then
                info = {}
                infoByPart[part] = info
            end
            info.version = insertedCache and insertedCache.version or 0
            info.classId = part:GetAttribute("ClassId")
            info.name = part.Name
            logicCount += 1
        end
    end
    local parts = NS.getRenderableParts(allParts, dataByPart)
    -- Billboards update individually: editing one block updates only that
    -- label, and a refresh where nothing changed costs almost nothing. Each
    -- live entry is stamped with the refresh generation so cleanup does not
    -- need a second per-refresh set.
    -- If something else keeps deleting every billboard, rebuilding all of them
    -- on every event turns into a freeze. Allow at most one mass rebuild per
    -- 1.5s and let the next refresh recover the rest.
    local missing = 0
    if guisEnabled then
        for _, part in ipairs(parts) do
            local entry = visualCache[part]
            if not entry or not entry.gui or not entry.gui.billboard or not entry.gui.billboard.Parent then
                missing += 1
            end
        end
    end
    local allowMassBuild = missing < 40 or (os.clock() - lastMassBuildAt) > 1.5
    if missing >= 40 and allowMassBuild then
        -- Only stamp the throttle when a mass rebuild is actually allowed.
        -- Stamping on every check would keep pushing the window forward and
        -- leave every billboard deleted forever.
        lastMassBuildAt = os.clock()
    end
    if guisEnabled then
        local labelStyle = NS.currentLabelStyle()
        for _, part in ipairs(parts) do
            local data = dataByPart[part]
            -- A version number replaces the raw payload, so the per-refresh
            -- signature does not copy a block's whole JSON string. The three
            -- fields come from the info cache filled above, so each block is
            -- read from the engine once per refresh, not twice.
            local info = infoByPart[part]
            local partName = info.name
            local classId = info.classId
            local version = info.version
            local entry = visualCache[part]
            if entry then
                entry.generation = generation
            end
            local opcode = type(data) == "table" and tonumber(data[1]) or nil
            local color = COLORS[opcode]
            if not color then
                color = Color3.new(1, 1, 1)
            end
            if not entry or not entry.gui or not entry.gui.billboard or not entry.gui.billboard.Parent then
                if allowMassBuild then
                    local description = NS.buildLabelDescription(part, data)
                    local gui = NS.createGui(part, part.Name, description, color, opcode)
                    visualCache[part] = {
                        partName = partName,
                        version = version,
                        classId = classId,
                        gui = gui,
                        generation = generation,
                    }
                end
            elseif entry.partName ~= partName or entry.version ~= version or entry.classId ~= classId
                or entry.gui.style ~= labelStyle then
                local description = NS.buildLabelDescription(part, data)
                local gui
                if entry.gui.style ~= labelStyle then
                    -- Style changed: rebuild this billboard with the selected layout.
                    gui = NS.createGui(part, part.Name, description, color, opcode)
                    entry.gui = gui
                else
                    -- Text-only change: update the existing labels instead of
                    -- destroying and recreating a billboard for every block.
                    gui = entry.gui
                    local titleText = NS.labelTitleText(part.Name, opcode, gui.style)
                    if gui.title.Text ~= titleText then
                        gui.title.Text = titleText
                    end
                    if gui.detail.Text ~= description then
                        gui.detail.Text = description
                    end
                    gui.frame.BackgroundColor3 = color
                    if gui.badge then
                        gui.badge.BackgroundColor3 = NS.labelBadgeColor(color)
                    end
                    if gui.badgeText then
                        gui.badgeText.Text = NS.labelShortName(opcode)
                    end
                    if gui.accent then
                        gui.accent.BackgroundColor3 = color
                    end
                end
                entry.partName = partName
                entry.version = version
                entry.classId = classId
            end
        end
    end
    for part, entry in pairs(visualCache) do
        if not guisEnabled or entry.generation ~= generation then
            if entry.gui and entry.gui.billboard and entry.gui.billboard.Parent then
                entry.gui.billboard:Destroy()
            end
            visualCache[part] = nil
        end
    end
    local wireCount = 0
    if wiresEnabled then
        local signature = NS.wireSignature(parts, dataByPart, sequencerWiresEnabled)
        if signature ~= lastWireSignature then
            local wireSyncStart = os.clock()
            wireCount = NS.syncWires(parts, sequencerWiresEnabled, dataByPart)
            NS.perf.wireSyncMs = (os.clock() - wireSyncStart) * 1000
            lastWireSignature = signature
            lastWireCount = wireCount
        else
            wireCount = lastWireCount
        end
    elseif lastWireSignature ~= nil then
        NS.clearWireConnectors()
        lastWireSignature = nil
        lastWireCount = 0
    end
    local refreshMs = os.clock() - refreshStart
    if lastStats.logicBlocks ~= logicCount or lastStats.renderedBlocks ~= #parts
        or lastStats.wireCount ~= wireCount or lastStats.dataVersion ~= dataVersion then
        -- Breakdown by opcode: tells you at a glance whether a build is mostly
        -- arithmetic, compares or I/O before you start hunting for perf. The
        -- decoded version catches an opcode swap that leaves the totals equal.
        local byType = {}
        for _, data in pairs(dataByPart) do
            local opcode = type(data) == "table" and tonumber(data[1]) or nil
            local key = opcode and (OPCODE_NAMES[opcode] or ("Opcode " .. opcode)) or "Unknown"
            byType[key] = (byType[key] or 0) + 1
        end
        lastStats = {
            logicBlocks = logicCount,
            renderedBlocks = #parts,
            wireCount = wireCount,
            byType = byType,
            dataVersion = dataVersion,
            refreshMs = refreshMs,
        }
        NS.updateStats()
    end
    -- Only the time row changes on a steady refresh, so update that one label
    -- instead of rebuilding the whole stats list.
    lastStats.refreshMs = refreshMs
    if not NS.perf then NS.perf = {} end
    NS.perf.refreshMs = refreshMs * 1000
    local refreshText = string.format("Refresh time: %.3f s", refreshMs)
    local statsTexts = statsRows.texts
    if statsTexts and statsTexts[4] and statsTexts[4] ~= refreshText then
        statsTexts[4] = refreshText
        statsRows[4]:Set(refreshText)
    end
end
function NS.refreshLabelAppearance(rebuild)
    local transparency = settings.labelBackgroundTransparency
    local style = NS.currentLabelStyle()
    for part, entry in pairs(visualCache) do
        local gui = entry.gui
        local data = NS.getData(part)
        local opcode = type(data) == "table" and tonumber(data[1]) or nil
        if (rebuild or (gui and gui.style ~= style)) and data then
            local description = NS.buildLabelDescription(part, data)
            local color = COLORS[opcode] or Color3.new(1, 1, 1)
            entry.gui = NS.createGui(part, part.Name, description, color, opcode)
        else
            local billboard = gui and gui.billboard
            if billboard and billboard.Parent then
                billboard.Size = NS.labelBillboardSize(style)
                billboard.StudsOffset = NS.labelBillboardOffset(style)
                gui.frame.BackgroundTransparency = style == "Minimal" and 1 or transparency
                -- ClassId visibility is part of the detail text, so rebuild only
                -- that string; the payload parser itself is still cached.
                if data then
                    local description = NS.buildLabelDescription(part, data)
                    local titleText = NS.labelTitleText(part.Name, opcode, gui.style)
                    if gui.title.Text ~= titleText then
                        gui.title.Text = titleText
                    end
                    if gui.detail.Text ~= description then
                        gui.detail.Text = description
                    end
                    if gui.badgeText then
                        gui.badgeText.Text = NS.labelShortName(opcode)
                    end
                end
            end
        end
    end
end
masInterpreter = {}
masInterpreter.toggle = NS.setVisuals
if IS_MAS then
VisualsTab:CreateToggle({
    Name = "Wire connectors",
    Default = wiresEnabled,
    Callback = function(enabled)
        wiresEnabled = enabled
        settings.showWires = enabled
        NS.setVisuals(wiresEnabled, guisEnabled, sequencerWiresEnabled)
        NS.saveSettings(enabled and "Wire connectors shown" or "Wire connectors hidden")
    end,
})
VisualsTab:CreateToggle({
    Name = "Logic block labels",
    Default = guisEnabled,
    Callback = function(enabled)
        guisEnabled = enabled
        settings.showLabels = enabled
        NS.setVisuals(wiresEnabled, guisEnabled, sequencerWiresEnabled)
        NS.saveSettings(enabled and "Logic labels shown" or "Logic labels hidden")
    end,
})
VisualsTab:CreateToggle({
    Name = "Sequencer wires",
    Default = sequencerWiresEnabled,
    Callback = function(enabled)
        sequencerWiresEnabled = enabled
        settings.showSequencerWires = enabled
        NS.setVisuals(wiresEnabled, guisEnabled, sequencerWiresEnabled)
        NS.saveSettings(enabled and "Sequencer wires shown" or "Sequencer wires hidden")
    end,
})
local renderDistanceInput = VisualsTab:CreateTextbox({
    Name = "Max render distance (studs)",
    Default = tostring(maxRenderDistance),
    Placeholder = "500",
})
local maxRenderedInput = VisualsTab:CreateTextbox({
    Name = "Max rendered logic blocks",
    Default = tostring(maxRendered),
    Placeholder = "200",
})
VisualsTab:CreateToggle({
    Name = "Freeze visuals (stop auto rebuilds)",
    Default = visualsFrozen,
    Callback = function(enabled)
        visualsFrozen = enabled
        if not enabled then
            partsDirty = true
            NS.scheduleVisualRefresh()
        end
    end,
})
VisualsTab:CreateButton({Name = "Rescan workspace now", Callback = function()
    partsDirty = true
    -- Force a wire rebuild too; the signature cache cannot see wires that were
    -- deleted externally or by another script.
    lastWireSignature = nil
    NS.setVisuals(wiresEnabled, guisEnabled, sequencerWiresEnabled)
end})
-- ==========================================================================
-- Settings tab. Controls here change live visuals immediately and persist to a
-- small JSON file, so a new executor session starts with the same preferences.
-- ==========================================================================
SettingsTab:CreateLabel("Changes save automatically to " .. SETTINGS_FILE .. ".")
settingsStatus = SettingsTab:CreateLabel(settingsLoadNote)
SettingsTab:CreateLabel("UI style")
local styleOptions = {}
local styleLabels = {}
local styleDefault
for _, name in ipairs(UI_STYLE_ORDER) do
    if UI_STYLES[name] then
        styleLabels[name] = UI_STYLES[name].label or name
        styleOptions[#styleOptions + 1] = styleLabels[name]
        if name == settings.uiStyle then
            styleDefault = styleLabels[name]
        end
    end
end
styleDefault = styleDefault or styleLabels.Default or styleOptions[1]
SettingsTab:CreateDropdown({
    Name = "UI style",
    Options = styleOptions,
    Default = styleDefault,
    Callback = function(choice)
        local nextStyle = "Default"
        for name, label in pairs(styleLabels) do
            if label == choice then
                nextStyle = name
                break
            end
        end
        -- Call the painter directly. Routing this through stylePicker meant that a
        -- picker that was never built (custom accent pane skipped) swallowed every
        -- style change without a word; applyUiStyle is the same function the
        -- picker wraps, so nothing is lost.
        NS.applyUiStyle(nextStyle)
        NS.saveSettings("UI style: " .. nextStyle)
    end,
})
SettingsTab:CreateLabel("Styles repaint the whole window: tabs, toggles, text boxes, the drawn tab icons, build markers and the editor. The script paints its own window, so Tab:CreateDropdown styles apply right away. A style you pick is remembered for the next session.")
-- ==========================================================================
-- Custom accent picker. Three RGB channels drive one colour; sliding rebuilds
-- the Custom palette (accent + hue-matched greys) and repaints live, so the
-- sliders are also the preview. Wrapped in a function so its locals stay out
-- of the main chunk's register budget.
-- ==========================================================================
;(function()
    local page = SettingsTab and SettingsTab._page
    if not page then
        return
    end
    -- game:GetService, not a bare global: the only locals named UserInputService
    -- are inside the library closure and inside openLogicGraph.
    local uis = game:GetService("UserInputService")
    local seed = Color3.fromHex(type(settings.uiCustom) == "string" and settings.uiCustom or "#5E73FF")
    local channels = {
        math.floor(seed.R * 255 + 0.5),
        math.floor(seed.G * 255 + 0.5),
        math.floor(seed.B * 255 + 0.5),
    }
    SettingsTab._order += 1
    local panel = Instance.new("Frame")
    panel.Name = "MAS_CustomAccent"
    panel.Size = UDim2.new(1, 0, 0, 150)
    panel.BackgroundColor3 = VLib.Theme.Element
    panel.BorderSizePixel = 0
    panel.LayoutOrder = SettingsTab._order
    panel.Parent = page
    panel:SetAttribute("ElementColor", "Element")
    local panelCorner = Instance.new("UICorner")
    panelCorner.CornerRadius = UDim.new(0, 6)
    panelCorner.Parent = panel
    local swatch, hexLabel
    local lastApply = 0
    local function currentAccent()
        return Color3.fromRGB(channels[1], channels[2], channels[3])
    end
    local function hexOf()
        return string.format("#%02X%02X%02X", channels[1], channels[2], channels[3])
    end
    local function refresh(commit)
        local accent = currentAccent()
        -- Paint from the live palette: VLib.Theme is replaced wholesale by a style
        -- switch, so the colours captured while building would be stale.
        local theme = VLib.Theme or VLib
        if panel.Parent then
            panel.BackgroundColor3 = theme.Element
        end
        if swatch and swatch.Parent then
            swatch.BackgroundColor3 = accent
        end
        if hexLabel and hexLabel.Parent then
            hexLabel.Text = string.format("%s   R %d   G %d   B %d", hexOf(), channels[1], channels[2], channels[3])
            hexLabel.TextColor3 = theme.SubText
        end
        settings.uiCustom = hexOf()
        local now = os.clock()
        if commit or now - lastApply > 0.06 then
            lastApply = now
            NS.applyUiStyle("Custom")
        end
        if commit then
            NS.saveSettings("Custom accent " .. settings.uiCustom)
        end
    end
    local dragging
    local channelParts = {}
    local function addChannel(index, letter, tint)
        local row = Instance.new("Frame")
        row.BackgroundTransparency = 1
        row.Size = UDim2.new(1, -20, 0, 26)
        row.Position = UDim2.new(0, 10, 0, 6 + (index - 1) * 30)
        row.Parent = panel
        local tag = Instance.new("TextLabel")
        tag.BackgroundTransparency = 1
        tag.Size = UDim2.new(0, 16, 1, 0)
        tag.Font = Enum.Font.Code
        tag.TextSize = 14
        tag.TextColor3 = tint
        tag.TextXAlignment = Enum.TextXAlignment.Left
        tag.Text = letter
        tag.Parent = row
        local track = Instance.new("Frame")
        track.Size = UDim2.new(1, -96, 0, 8)
        track.Position = UDim2.new(0, 22, 0.5, -4)
        track.BackgroundColor3 = VLib.Theme.Secondary
        track.BorderSizePixel = 0
        track.Parent = row
        track:SetAttribute("ElementColor", "Secondary")
        local trackCorner = Instance.new("UICorner")
        trackCorner.CornerRadius = UDim.new(0.5, 0)
        trackCorner.Parent = track
        local fill = Instance.new("Frame")
        fill.Size = UDim2.new(channels[index] / 255, 0, 1, 0)
        fill.BackgroundColor3 = tint
        fill.BorderSizePixel = 0
        fill.Parent = track
        local fillCorner = Instance.new("UICorner")
        fillCorner.CornerRadius = UDim.new(0.5, 0)
        fillCorner.Parent = fill
        local valueBox = Instance.new("TextBox")
        valueBox.Size = UDim2.new(0, 52, 0, 22)
        valueBox.Position = UDim2.new(1, -56, 0.5, -11)
        valueBox.BackgroundColor3 = VLib.Theme.Secondary
        valueBox.BorderSizePixel = 0
        valueBox.Font = Enum.Font.Code
        valueBox.TextSize = 13
        valueBox.TextColor3 = VLib.Theme.Text
        valueBox.Text = tostring(channels[index])
        valueBox.Parent = row
        valueBox:SetAttribute("ElementColor", "Secondary")
        valueBox:SetAttribute("TextColor", "Text")
        tag:SetAttribute("TextColor", "Text")
        channelParts[#channelParts + 1] = {
            track = track, fill = fill, box = valueBox, tag = tag,
            label = letter, tint = tint,
        }
        local function setValue(raw)
            local next_ = math.clamp(math.floor(tonumber(raw) or channels[index]), 0, 255)
            channels[index] = next_
            fill.Size = UDim2.new(next_ / 255, 0, 1, 0)
            valueBox.Text = tostring(next_)
            refresh(false)
        end
        local function fromPointer(x)
            local width = math.max(track.AbsoluteSize.X, 1)
            local alpha = math.clamp((x - track.AbsolutePosition.X) / width, 0, 1)
            setValue(math.floor(alpha * 255 + 0.5))
        end
        track.InputBegan:Connect(function(input)
            local kind = input.UserInputType
            if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
                dragging = fromPointer
                fromPointer(input.Position.X)
            end
        end)
        valueBox.FocusLost:Connect(function()
            setValue(valueBox.Text)
            NS.saveSettings("Custom accent " .. settings.uiCustom)
        end)
    end
    addChannel(1, "R", Color3.fromRGB(255, 118, 118))
    addChannel(2, "G", Color3.fromRGB(140, 220, 160))
    addChannel(3, "B", Color3.fromRGB(122, 166, 255))
    swatch = Instance.new("Frame")
    swatch.Size = UDim2.new(0, 64, 0, 30)
    swatch.Position = UDim2.new(0, 10, 0, 104)
    swatch.BackgroundColor3 = currentAccent()
    swatch.BorderSizePixel = 0
    swatch.Parent = panel
    local swatchCorner = Instance.new("UICorner")
    swatchCorner.CornerRadius = UDim.new(0, 5)
    swatchCorner.Parent = swatch
    hexLabel = Instance.new("TextLabel")
    hexLabel.BackgroundTransparency = 1
    hexLabel.Size = UDim2.new(1, -90, 0, 30)
    hexLabel.Position = UDim2.new(0, 84, 0, 104)
    hexLabel.Font = Enum.Font.Code
    hexLabel.TextSize = 13
    hexLabel.TextColor3 = VLib.Theme.SubText
    hexLabel.TextXAlignment = Enum.TextXAlignment.Left
    hexLabel.Text = hexOf()
    hexLabel.Parent = panel
    hexLabel:SetAttribute("TextColor", "SubText")
    -- Called whenever a style is picked: re-derive every colour this panel owns.
    local function reskin()
        local theme = VLib.Theme or VLib
        for _, part in ipairs(channelParts) do
            part.track.BackgroundColor3 = theme.Secondary
            part.box.BackgroundColor3 = theme.Secondary
            part.box.TextColor3 = theme.Text
            part.tag.TextColor3 = part.label == "R" and Color3.fromRGB(255, 118, 118)
                or part.label == "G" and Color3.fromRGB(140, 220, 160)
                or Color3.fromRGB(122, 166, 255)
        end
        if panel.Parent then
            panel.BackgroundColor3 = theme.Element
        end
        if hexLabel and hexLabel.Parent then
            hexLabel.TextColor3 = theme.SubText
        end
    end
    styleRepaints[#styleRepaints + 1] = reskin
    reskin()
    track(uis.InputChanged:Connect(function(input)
        local kind = input.UserInputType
        if dragging and (kind == Enum.UserInputType.MouseMovement or kind == Enum.UserInputType.Touch) then
            dragging(input.Position.X)
        end
    end))
    track(uis.InputEnded:Connect(function(input)
        local kind = input.UserInputType
        if dragging and (kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch) then
            dragging = nil
            NS.saveSettings("Custom accent " .. settings.uiCustom)
        end
    end))
end)()
SettingsTab:CreateLabel("Label appearance")
local labelScaleInput = SettingsTab:CreateTextbox({
    Name = "Label scale (0.5 - 2)",
    Default = tostring(settings.labelScale),
    Placeholder = "1",
})
local labelTransparencyInput = SettingsTab:CreateTextbox({
    Name = "Label background transparency (0 - 1)",
    Default = tostring(settings.labelBackgroundTransparency),
    Placeholder = "0.5",
})
SettingsTab:CreateDropdown({
    Name = "Label style",
    Options = LABEL_STYLE_ORDER,
    Default = settings.labelStyle,
    Callback = function(style)
        if not LABEL_STYLES[style] then
            return
        end
        settings.labelStyle = style
        NS.refreshLabelAppearance(true)
        NS.saveSettings("Label style: " .. style)
    end,
})
SettingsTab:CreateLabel("Detailed: full card  •  Compact: one line  •  Badge: type chip  •  Minimal: text only")
SettingsTab:CreateButton({Name = "Apply label appearance", Callback = function()
    settings.labelScale = NS.clampSettingNumber(labelScaleInput:Get(), 0.5, 2, settings.labelScale)
    settings.labelBackgroundTransparency = NS.clampSettingNumber(
        labelTransparencyInput:Get(), 0, 1, settings.labelBackgroundTransparency)
    labelScaleInput:Set(tostring(settings.labelScale))
    labelTransparencyInput:Set(tostring(settings.labelBackgroundTransparency))
    NS.refreshLabelAppearance()
    NS.saveSettings("Label appearance applied")
end})
SettingsTab:CreateToggle({
    Name = "Show ClassId on labels",
    Default = settings.showClassId,
    Callback = function(enabled)
        settings.showClassId = enabled
        NS.refreshLabelAppearance()
        NS.saveSettings(enabled and "ClassId shown" or "ClassId hidden")
    end,
})
SettingsTab:CreateLabel("Live presence")
SettingsTab:CreateToggle({
    Name = "List people using this script (share a heartbeat)",
    Default = settings.presence,
    Callback = function(enabled)
        settings.presence = enabled and true or false
        NS.saveSettings(enabled and "Presence on" or "Presence off")
        if settings.presence then
            presence.start()
        else
            presence.stop()
        end
    end,
})
SettingsTab:CreateLabel("Build info overlay")
SettingsTab:CreateLabel("Marks the parts the game resizes when your build hits the part limit, tinted by distance. Clicking the Stats button focuses the part the server resized last.")
SettingsTab:CreateToggle({
    Name = "Show build info markers",
    Default = settings.showBuildInfo,
    Callback = function(enabled)
        settings.showBuildInfo = enabled and true or false
        NS.saveSettings(enabled and "Build markers shown" or "Build markers hidden")
    end,
})
local nearRadiusInput = SettingsTab:CreateTextbox({
    Name = "Near distance (studs, warm tint inside it)",
    Default = tostring(settings.nearRadius),
    Placeholder = "220",
})
SettingsTab:CreateButton({Name = "Show build info again", Callback = function()
    settings.showBuildInfo = true
    NS.saveSettings("Build markers shown")
end})
SettingsTab:CreateButton({Name = "Apply near distance", Callback = function()
    settings.nearRadius = NS.clampSettingNumber(nearRadiusInput:Get(), 10, 2000, settings.nearRadius)
    nearRadiusInput:Set(tostring(settings.nearRadius))
    NS.saveSettings("Build marker distance set")
end})
SettingsTab:CreateLabel("Wires")
SettingsTab:CreateToggle({
    Name = "Animate wire dots (turn off on low-end devices)",
    Default = settings.wireAnimation,
    Callback = function(enabled)
        settings.wireAnimation = enabled
        lastWireSignature = nil
        NS.setVisuals(wiresEnabled, guisEnabled, sequencerWiresEnabled)
        NS.saveSettings(enabled and "Wire animation enabled" or "Wire animation disabled")
    end,
})
local wireWidthInput = SettingsTab:CreateTextbox({
    Name = "Wire thickness (0.01 - 0.5)",
    Default = tostring(settings.wireWidth),
    Placeholder = "0.08",
})
SettingsTab:CreateButton({Name = "Apply wire thickness", Callback = function()
    settings.wireWidth = NS.clampSettingNumber(wireWidthInput:Get(), 0.01, 0.5, settings.wireWidth)
    wireWidthInput:Set(tostring(settings.wireWidth))
    lastWireSignature = nil
    NS.setVisuals(wiresEnabled, guisEnabled, sequencerWiresEnabled)
    NS.saveSettings("Wire thickness applied")
end})
SettingsTab:CreateLabel("Logic graph")
SettingsTab:CreateToggle({
    Name = "Show connection wires",
    Default = settings.graphShowWires,
    Callback = function(enabled)
        settings.graphShowWires = enabled
        if graphCurrent and graphCurrent.updateWireVisibility then
            graphCurrent.updateWireVisibility()
        end
        NS.saveSettings(enabled and "Graph wires shown" or "Graph wires hidden")
    end,
})
SettingsTab:CreateToggle({
    Name = "Animate graph backdrop",
    Default = settings.graphAnimateBackground,
    Callback = function(enabled)
        settings.graphAnimateBackground = enabled
        NS.saveSettings(enabled and "Graph backdrop animated" or "Graph backdrop paused")
    end,
})
local graphTransparencyInput = SettingsTab:CreateTextbox({
    Name = "Background transparency (0 - 0.85)",
    Default = tostring(settings.graphBackgroundTransparency),
    Placeholder = "0",
})
SettingsTab:CreateButton({Name = "Apply graph transparency", Callback = function()
    settings.graphBackgroundTransparency = NS.clampSettingNumber(
        graphTransparencyInput:Get(), 0, 0.85, settings.graphBackgroundTransparency)
    graphTransparencyInput:Set(tostring(settings.graphBackgroundTransparency))
    if graphCurrent and graphCurrent.background then
        graphCurrent.background.BackgroundTransparency = settings.graphBackgroundTransparency
    end
    NS.saveSettings("Graph transparency applied")
end})
SettingsTab:CreateToggle({
    Name = "Snap graph nodes to a 20-pixel grid",
    Default = settings.graphSnapToGrid,
    Callback = function(enabled)
        settings.graphSnapToGrid = enabled and true or false
        NS.saveSettings(enabled and "Graph nodes snap to grid" or "Graph node snap off")
    end,
})
SettingsTab:CreateToggle({
    Name = "Remember graph layout",
    Default = settings.graphRememberLayout,
    Callback = function(enabled)
        settings.graphRememberLayout = enabled
        NS.saveSettings(enabled and "Graph layout will be remembered" or "Graph layout will not be saved")
    end,
})
SettingsTab:CreateButton({Name = "Reset graph layout", Callback = function()
    settings.graphLayout = nil
    graphPendingState = nil
    if graphCurrent then
        graphCurrent.background.Size = UDim2.new(0.9, 0, 0.85, 0)
        graphCurrent.background.Position = UDim2.fromScale(0.5, 0.5)
        graphCurrent.content.Position = UDim2.fromOffset(40, 40)
        graphCurrent.scale.Scale = 1
    end
    NS.saveSettings("Graph layout reset")
end})
SettingsTab:CreateLabel("Auto-reload")
SettingsTab:CreateLabel("Queues this script to run again after a teleport (a new server). Needs the script file in the executor workspace and an executor with queue_on_teleport.")
SettingsTab:CreateToggle({
    Name = "Auto-reload after teleport",
    Default = settings.autoReload,
    Callback = function(enabled)
        settings.autoReload = enabled and true or false
        NS.saveSettings(enabled and "Auto-reload on" or "Auto-reload off")
        local ok, note = NS.applyAutoReload()
        if settingsStatus then
            settingsStatus:Set(note .. (ok and " - saved." or ""))
        end
    end,
})
SettingsTab:CreateLabel("Performance presets")
local function applyPerformancePreset(distance, limit, name)
    maxRenderDistance = distance
    maxRendered = limit
    settings.renderDistance = distance
    settings.maxRendered = limit
    renderDistanceInput:Set(tostring(distance))
    maxRenderedInput:Set(tostring(limit))
    NS.setVisuals(wiresEnabled, guisEnabled, sequencerWiresEnabled)
    NS.saveSettings(name .. " preset applied")
end
SettingsTab:CreateButton({Name = "Low: 250 studs / 80 blocks", Callback = function()
    applyPerformancePreset(250, 80, "Low")
end})
SettingsTab:CreateButton({Name = "Balanced: 500 studs / 200 blocks", Callback = function()
    applyPerformancePreset(500, 200, "Balanced")
end})
SettingsTab:CreateButton({Name = "High: 1,000 studs / 500 blocks", Callback = function()
    applyPerformancePreset(1000, 500, "High")
end})
SettingsTab:CreateButton({Name = "Performance mode (Low + no animations)", Callback = function()
    applyPerformancePreset(250, 80, "Performance")
    settings.wireAnimation = false
    settings.graphAnimateBackground = false
    lastWireSignature = nil
    NS.setVisuals(wiresEnabled, guisEnabled, sequencerWiresEnabled)
    NS.saveSettings("Performance mode applied")
end})
SettingsTab:CreateLabel("Capabilities")
SettingsTab:CreateLabel(string.format(
    "loadstring %s  -  HttpGet %s  -  writefile %s  -  readfile %s  -  listfiles %s",
    type(loadstring) == "function" and "available" or "MISSING",
    type(game.HttpGet) == "function" and "available" or "MISSING",
    type(writefile) == "function" and "available" or "MISSING",
    type(readfile) == "function" and "available" or "MISSING",
    type(listfiles) == "function" and "available" or "MISSING"))
SettingsTab:CreateButton({Name = "Reset settings to defaults", Callback = function()
    for key, value in pairs(DEFAULT_SETTINGS) do
        if type(value) == "table" then
            settings[key] = table.clone(value)
        else
            settings[key] = value
        end
    end
    NS.saveSettings("Settings reset to defaults")
    if settingsStatus then
        settingsStatus:Set("Settings reset to defaults - saved.")
    end
end})
SettingsTab:CreateLabel("Last error")
local lastErrorLabel = SettingsTab:CreateLabel(NS.lastError or "None recorded")
SettingsTab:CreateButton({Name = "Copy last error", Callback = function()
    if type(setclipboard) == "function" and NS.lastError then
        setclipboard(NS.lastError)
        if settingsStatus then settingsStatus:Set("Last error copied.") end
    elseif NS.lastError then
        print(NS.lastError)
        if settingsStatus then settingsStatus:Set("No clipboard API; printed to console.") end
    else
        if settingsStatus then settingsStatus:Set("No error recorded.") end
    end
end})
SettingsTab:CreateButton({Name = "Save settings now", Callback = function()
    NS.saveSettings("Settings saved")
end})
-- Static checks over the current build. Nothing here needs the server: every
-- signal id lives in the client-side attributes, so a full pass is instant.
local validationRows = {}
local validationIssues = {}
local validationFocus = 0
local validationStatus = ValidateTab:CreateLabel("Run validation to list problems in the current build.")
-- The default Roblox camera scripts rewrite CurrentCamera.CFrame every frame,
-- so a one-shot assignment is undone immediately. Switching to Scriptable for
-- the duration of the fly-over is what makes the move actually visible.
local focusToken = 0
local focusMarkerToken = 0
local focusMarkers = {}
local focusRestoreType = Enum.CameraType.Custom
local FOCUS_MARKER_NAMES = {
    MASFocusHighlight = true,
    MASFocusBox = true,
    MASFocusLabel = true,
}
-- The marker list only knows about what THIS run created. A re-executed script (or a
-- focus that was cut short) leaves captions behind that nothing can reach any more, so
-- cleanup also sweeps by name; that is what used to leave a label floating forever.
local function sweepFocusMarkers()
    local pending = {}
    for _, descendant in ipairs(workspace:GetDescendants()) do
        if FOCUS_MARKER_NAMES[descendant.Name] then
            pending[#pending + 1] = descendant
        end
    end
    for _, instance in ipairs(pending) do
        if instance.Parent then
            instance:Destroy()
        end
    end
end
local function clearFocusMarkers(token)
    -- A timer left over from an earlier focus must not clear a newer highlight.
    if token and token ~= focusMarkerToken then
        return
    end
    for _, instance in ipairs(focusMarkers) do
        if instance and instance.Parent then
            instance:Destroy()
        end
    end
    table.clear(focusMarkers)
    sweepFocusMarkers()
end
-- Purge anything an earlier execution of this script left in the place.
task.defer(function()
    pcall(sweepFocusMarkers)
end)
local function markPart(part, text)
    focusMarkerToken = focusMarkerToken + 1
    local markerToken = focusMarkerToken
    clearFocusMarkers()
    -- Keep the mark until the next focus, but not for a full minute: the caption sits
    -- on top of the block it describes. The token check below keeps a fresh focus from
    -- being wiped by an older timer.
    task.delay(12, function()
        clearFocusMarkers(markerToken)
    end)
    local highlight = Instance.new("Highlight")
    highlight.Name = "MASFocusHighlight"
    highlight.Adornee = part
    highlight.FillColor = Color3.fromRGB(255, 145, 30)
    highlight.FillTransparency = 0.45
    highlight.OutlineColor = Color3.fromRGB(255, 235, 150)
    highlight.OutlineTransparency = 0
    highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    highlight.Parent = part
    focusMarkers[#focusMarkers + 1] = highlight
    -- Highlight alone is easy to miss on a small block, so the block also gets
    -- a selection outline and a floating caption naming the problem.
    local box = Instance.new("SelectionBox")
    box.Name = "MASFocusBox"
    box.Adornee = part
    box.LineThickness = 0.08
    box.SurfaceTransparency = 0.92
    box.Color3 = Color3.fromRGB(255, 205, 90)
    box.Parent = part
    focusMarkers[#focusMarkers + 1] = box
    local billboard = Instance.new("BillboardGui")
    billboard.Name = "MASFocusLabel"
    billboard.Adornee = part
    billboard.Size = UDim2.fromOffset(260, 34)
    billboard.StudsOffset = Vector3.new(0, math.max(2.5, part.Size.Y * 0.6 + 1.5), 0)
    billboard.AlwaysOnTop = true
    billboard.MaxDistance = 400
    billboard.Parent = part
    local label = Instance.new("TextLabel")
    label.Size = UDim2.fromScale(1, 1)
    label.BackgroundColor3 = Color3.fromRGB(14, 14, 18)
    label.BackgroundTransparency = 0.1
    label.BorderSizePixel = 0
    label.Text = text
    label.TextColor3 = Color3.fromRGB(255, 214, 130)
    label.TextSize = 14
    label.Font = Enum.Font.GothamMedium
    label.TextWrapped = true
    label.Parent = billboard
    local padding = Instance.new("UICorner")
    padding.CornerRadius = UDim.new(0, 6)
    padding.Parent = label
    focusMarkers[#focusMarkers + 1] = billboard
end
focusCleanup = function()
    focusToken = focusToken + 1
    clearFocusMarkers()
    local camera = workspace.CurrentCamera
    if camera and camera.CameraType == Enum.CameraType.Scriptable then
        camera.CameraType = focusRestoreType
    end
end
local function focusPart(part, text)
    local camera = workspace.CurrentCamera
    if not (camera and part and part:IsDescendantOf(workspace)) then
        return false, "that block is gone - run validation again"
    end
    focusToken = focusToken + 1
    local token = focusToken
    -- Never capture Scriptable as the type to restore to: a second click during
    -- a fly-over would otherwise "restore" the camera into a permanent lock.
    if camera.CameraType ~= Enum.CameraType.Scriptable then
        focusRestoreType = camera.CameraType
    end
    local startCFrame = camera.CFrame
    local targetCFrame = CFrame.lookAt(part.Position + Vector3.new(9, 9, 9), part.Position)
    camera.CameraType = Enum.CameraType.Scriptable
    local elapsed = 0
    local connection
    connection = game:GetService("RunService").RenderStepped:Connect(function(delta)
        if token ~= focusToken then
            connection:Disconnect()
            return
        end
        elapsed = elapsed + delta
        local alpha = math.min(elapsed / 0.35, 1)
        alpha = alpha * alpha * (3 - 2 * alpha)
        camera.CFrame = startCFrame:Lerp(targetCFrame, alpha)
        if alpha >= 1 then
            connection:Disconnect()
        end
    end)
    -- Hold the view until the player actually looks away or walks off, with a
    -- hard cap so a stuck character or idle session cannot leave the camera
    -- locked. A short ignore window keeps a twitchy mouse from cancelling it.
    local holdElapsed = 0
    local holdConnection
    holdConnection = game:GetService("RunService").RenderStepped:Connect(function(delta)
        if token ~= focusToken then
            holdConnection:Disconnect()
            return
        end
        holdElapsed = holdElapsed + delta
        if holdElapsed < 1.2 then
            return
        end
        local mouseDelta = game:GetService("UserInputService"):GetMouseDelta()
        local movedMouse = math.abs(mouseDelta.X) + math.abs(mouseDelta.Y) > 4
        local walking = false
        if type(game:GetService("UserInputService").IsKeyDown) == "function" then
            local keys = game:GetService("UserInputService")
            walking = keys:IsKeyDown(Enum.KeyCode.W) or keys:IsKeyDown(Enum.KeyCode.A)
                or keys:IsKeyDown(Enum.KeyCode.S) or keys:IsKeyDown(Enum.KeyCode.D)
                or keys:IsKeyDown(Enum.KeyCode.Space)
        end
        if movedMouse or walking or holdElapsed > 15 then
            holdConnection:Disconnect()
            if token == focusToken and camera.CameraType == Enum.CameraType.Scriptable then
                camera.CameraType = focusRestoreType
                if not camera.CameraSubject then
                    local focusPlayer = game:GetService("Players").LocalPlayer
                    local character = focusPlayer and focusPlayer.Character
                    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
                    if humanoid then
                        camera.CameraSubject = humanoid
                    end
                end
            end
        end
    end)
    -- A marker failure must never leave the camera locked in Scriptable.
    pcall(markPart, part, text or ("ISSUE - " .. part.Name))
    return true
end
local function runValidation()
    local parts = NS.getParts()
    local dataByPart = {}
    for _, part in ipairs(parts) do
        dataByPart[part] = NS.getData(part)
    end
    local matches = NS.findMatchingInputs(parts, dataByPart, nil, false)
    local issues = {}
    local unconnected = 0
    for _, part in ipairs(parts) do
        local wanted = select(1, NS.getPortCounts(part, dataByPart[part]))
        if wanted > 0 then
            local connected = 0
            for _, match in ipairs(matches[part] or EMPTY_IDS) do
                if match.source then
                    connected = connected + 1
                end
            end
            if connected < wanted then
                unconnected = unconnected + 1
                issues[#issues + 1] = {
                    part = part,
                    text = string.format("%s - %d/%d inputs connected", part.Name, connected, wanted),
                }
            end
        end
    end
    local owners = {}
    for _, part in ipairs(parts) do
        -- A block can name the same output twice (for example both fields of a
        -- two-output block). It is still one emitter, not a duplicate signal.
        local seenIds = {}
        for _, id in ipairs(NS.getOutputSignalIds(dataByPart[part])) do
            if not seenIds[id] then
                seenIds[id] = true
                owners[id] = owners[id] or {}
                table.insert(owners[id], part)
            end
        end
    end
    local duplicateSignals = 0
    local duplicateIds = {}
    for id, list in pairs(owners) do
        if #list > 1 then
            duplicateSignals = duplicateSignals + 1
            duplicateIds[#duplicateIds + 1] = id
        end
    end
    -- pairs() over the owner map is unordered; sort so Focus next issue walks
    -- duplicate signals in a stable, repeatable order.
    table.sort(duplicateIds, function(a, b)
        local numberA, numberB = tonumber(a), tonumber(b)
        if numberA and numberB then
            return numberA < numberB
        elseif numberA then
            return true
        elseif numberB then
            return false
        end
        return tostring(a) < tostring(b)
    end)
    for _, id in ipairs(duplicateIds) do
        local list = owners[id]
        issues[#issues + 1] = {
            part = list[2],
            text = string.format("signal %s emitted by %d blocks", id, #list),
        }
    end
    validationIssues = issues
    validationFocus = 0
    local summary = string.format("%d blocks - %d unconnected-input blocks - %d duplicated signals",
        #parts, unconnected, duplicateSignals)
    validationStatus:Set(#issues == 0 and (summary .. " - no issues") or (summary .. " - press Focus next issue"))
    local rows = {summary}
    for index = 1, math.min(#issues, 12) do
        rows[#rows + 1] = issues[index].text
    end
    if #issues > 12 then
        rows[#rows + 1] = string.format("... %d more", #issues - 12)
    end
    for index, text in ipairs(rows) do
        local row = validationRows[index]
        if row then
            row:Set(text)
        else
            validationRows[index] = ValidateTab:CreateLabel(text)
        end
    end
    for index = #rows + 1, #validationRows do
        validationRows[index]:Set("")
    end
end
ValidateTab:CreateButton({
    Name = "Run validation",
    Callback = function()
        local ok, err = pcall(runValidation)
        if not ok then
            validationStatus:Set("Validation failed: " .. tostring(err))
        end
    end,
})
ValidateTab:CreateButton({
    Name = "Focus next issue",
    Callback = function()
        local ok, err = pcall(function()
            if #validationIssues == 0 then
                runValidation()
            end
            if #validationIssues == 0 then
                validationStatus:Set("No issues to focus - the build passed both checks.")
                return
            end
            validationFocus = validationFocus % #validationIssues + 1
            local issue = validationIssues[validationFocus]
            local focused, focusError = focusPart(issue.part, issue.text)
            if focused then
                validationStatus:Set(string.format("Issue %d/%d: %s", validationFocus, #validationIssues, issue.text))
            else
                validationStatus:Set(string.format("Issue %d/%d: %s (%s)", validationFocus, #validationIssues, issue.text, tostring(focusError)))
            end
        end)
        if not ok then
            validationStatus:Set("Focus failed: " .. tostring(err))
        end
    end,
})
StatsTab:CreateButton({Name = "Refresh stats", Callback = function()
    -- Re-scan first: redrawing lastStats alone did nothing after a frozen or
    -- missed refresh, which made the button look broken.
    partsDirty = true
    NS.setVisuals(wiresEnabled, guisEnabled, sequencerWiresEnabled)
    NS.updateStats()
end})
StatsTab:CreateLabel("The game shrinks your build when it passes its part limit. These two parts are the ones it resizes: jump to them to see what is holding the count up.")
StatsTab:CreateButton({Name = "Focus the part that limited the build", Callback = function()
    local info = nil
    if type(getBuildInfo) == "function" then
        local ok, result = pcall(getBuildInfo)
        if ok and type(result) == "table" then
            info = result
        end
    end
    if not info or not (info.lastPart or info.firstPart) then
        warn("[MAS] Build info is not available from the game right now.")
        return
    end
    NS.requestBuildFocus(info.lastPart or info.firstPart)
end})
StatsTab:CreateButton({Name = "Toggle build info markers", Callback = function()
    settings.showBuildInfo = not settings.showBuildInfo
    NS.saveSettings(settings.showBuildInfo and "Build markers shown" or "Build markers hidden")
end})
VisualsTab:CreateButton({Name = "Apply render limits", Callback = function()
    local distance = tonumber(renderDistanceInput:Get())
    local count = tonumber(maxRenderedInput:Get())
    if distance then
        maxRenderDistance = NS.clampSettingNumber(distance, 0, 1000000, maxRenderDistance)
    end
    if count then
        maxRendered = math.floor(NS.clampSettingNumber(count, 0, 1000000, maxRendered))
    end
    renderDistanceInput:Set(tostring(maxRenderDistance))
    maxRenderedInput:Set(tostring(maxRendered))
    settings.renderDistance = maxRenderDistance
    settings.maxRendered = maxRendered
    NS.setVisuals(wiresEnabled, guisEnabled, sequencerWiresEnabled)
    NS.saveSettings("Render limits applied")
end})
VisualsTab:CreateButton({Name = "Destroy GUI", Callback = function()
    if unloadInterpreter then
        unloadInterpreter()
    end
end})
end
if IS_MAS then
    NS.setVisuals(wiresEnabled, guisEnabled, sequencerWiresEnabled)
end
local refreshQueued = false
local lastRefreshAt = 0
local refreshSuppressed = false
function NS.scheduleVisualRefresh()
    if not IS_MAS or unloaded or refreshQueued or refreshSuppressed or visualsFrozen then
        return
    end
    -- Coalesce bursts and cap the refresh rate so a build tool that rewrites
    -- data every drag frame can never saturate a frame with visual work.
    -- A 0.005 s window coalesces bursts and still keeps the physical nodes and wires close behind the change.
    local delay = 0.005
    local since = os.clock() - lastRefreshAt
    if since < 0.005 then
        delay = math.max(delay, 0.005 - since)
    end
    refreshQueued = true
    task.delay(delay, function()
        refreshQueued = false
        if unloaded then
            return
        end
        lastRefreshAt = os.clock()
        local ok, err = pcall(NS.setVisuals, wiresEnabled, guisEnabled, sequencerWiresEnabled)
        if not ok then
            NS.lastError = tostring(err)
        end
    end)
end
-- Visual watchers and the initial block count are MaS-only. In an
-- arbitrary game the workspace can stream thousands of parts, and every
-- part here would add three signals that are never disconnected: the
-- client hitches on execute and can die outright. Outside MaS this
-- build only needs the Export tab, so none of this runs.
if IS_MAS then
    local watchedParts = setmetatable({}, {__mode = "k"})
    local watchedInsertedValues = setmetatable({}, {__mode = "k"})
    local function watchInsertedValue(inserted)
        if NS.isGeneratedVisual(inserted) or watchedInsertedValues[inserted] then
            return
        end
        watchedInsertedValues[inserted] = true
        track(inserted.Changed:Connect(NS.scheduleVisualRefresh))
    end
    local function watchPart(part)
        if NS.isGeneratedVisual(part) or watchedParts[part] then
            return
        end
        watchedParts[part] = true
        track(part:GetAttributeChangedSignal("ClassId"):Connect(NS.scheduleVisualRefresh))
        -- Renaming a block changes its label title, so refresh once per rename.
        track(part:GetPropertyChangedSignal("Name"):Connect(NS.scheduleVisualRefresh))
        -- Moving a part does not need a rebuild: billboards are adorned to it and
        -- wire attachments/beams follow it automatically. Watching CFrame here used
        -- to trigger a full rebuild on every drag frame, which froze the game.
        local inserted = NS.getInserted(part)
        if inserted and inserted:IsA("StringValue") then
            watchInsertedValue(inserted)
        end
    end
    -- getParts already holds every base part, so reuse that traversal instead
    -- of walking the whole workspace again just to attach watchers. watchPart
    -- also subscribes to that part's Inserted value, which covers the old
    -- Inserted branch for parts that are not blocks yet.
    local initialParts = NS.getParts()
    for _, part in ipairs(initialParts) do
        watchPart(part)
    end
    track(workspace.DescendantAdded:Connect(function(instance)
        if NS.isGeneratedVisual(instance) then
            return
        end
        if instance:IsA("BasePart") then
            watchPart(instance)
            partsDirty = true
            if NS.getData(instance) or instance:GetAttribute("ClassId") ~= nil then
                NS.scheduleVisualRefresh()
            end
        elseif instance.Name == "Inserted" and instance:IsA("StringValue")
            and instance.Parent and instance.Parent:IsA("BasePart") then
            NS.noInsertedParts[instance.Parent] = nil
            watchInsertedValue(instance)
            NS.scheduleVisualRefresh()
        end
    end))
    track(workspace.DescendantRemoving:Connect(function(instance)
        if NS.isGeneratedVisual(instance) then
            return
        end
        if instance:IsA("BasePart") then
            -- getParts can reuse its cache until the next refresh instead of
            -- checking IsDescendantOf for every block; the removal already
            -- tells us the list changed.
            partsDirty = true
            if NS.getData(instance) or instance:GetAttribute("ClassId") ~= nil then
                NS.scheduleVisualRefresh()
            end
        elseif instance.Name == "Inserted" and instance:IsA("StringValue") then
            NS.scheduleVisualRefresh()
        end
    end))
    -- The initial setVisuals call above already counted every block; walking
    -- the whole workspace a second time just for this print doubled startup.
    print("MAS: displayed " .. lastStats.logicBlocks .. " logic blocks")
    print("MAS: wire connectors created: " .. lastStats.wireCount)
end
-- ==========================================================================
-- Model export / import: saves the workspace build to a local JSON file and
-- rebuilds it through the game's own build remotes (no game save/load used).
-- ==========================================================================
function NS.setupModelTab()
local PlayersService = game:GetService("Players")
local MODEL_FOLDER = "MAS_Models"
local MODEL_FORMAT = "MAS_MODEL_V1"
local function modelEnum(enumType, name, default)
    if type(name) ~= "string" then
        return default
    end
    local ok, value = pcall(function()
        return enumType[name]
    end)
    if ok and value then
        return value
    end
    return default
end
local function modelEncodeCFrame(cf)
    local x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = cf:GetComponents()
    return {x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22}
end
local function modelDecodeCFrame(data)
    if type(data) ~= "table" or #data < 12 then
        return CFrame.new()
    end
    return CFrame.new(data[1], data[2], data[3], data[4], data[5], data[6], data[7], data[8], data[9], data[10], data[11], data[12])
end
local function modelEncodeColor(color)
    return {math.round(color.R * 255), math.round(color.G * 255), math.round(color.B * 255)}
end
local function modelDecodeColor(data, fallback)
    if type(data) == "table" and #data >= 3 then
        return Color3.fromRGB(data[1], data[2], data[3])
    end
    return fallback or Color3.new(1, 1, 1)
end
-- SpecialMesh.VertexColor is a Vector3, not a Color3. Assigning a Color3
-- throws, which aborted SyncMesh1 before MeshType and MeshId were set and
-- left every imported mesh as the default SpecialMesh (a Head). Saved files
-- keep the 0-255 triple, so old {255, 255, 255} entries still decode as white.
local function modelEncodeVertexColor(value)
    if typeof(value) == "Vector3" then
        return {
            math.round(math.clamp(value.X, 0, 1) * 255),
            math.round(math.clamp(value.Y, 0, 1) * 255),
            math.round(math.clamp(value.Z, 0, 1) * 255),
        }
    end
    if typeof(value) == "Color3" then
        return modelEncodeColor(value)
    end
    return {255, 255, 255}
end
local function modelDecodeVertexColor(data, fallback)
    if type(data) == "table" and #data >= 3 then
        local x = tonumber(data[1]) or 255
        local y = tonumber(data[2]) or 255
        local z = tonumber(data[3]) or 255
        return Vector3.new(
            math.clamp(x / 255, 0, 1),
            math.clamp(y / 255, 0, 1),
            math.clamp(z / 255, 0, 1)
        )
    end
    return fallback or Vector3.new(1, 1, 1)
end
local function modelEncodeVector(vector)
    return {vector.X, vector.Y, vector.Z}
end
local function modelDecodeVector(data, fallback)
    if type(data) == "table" and #data >= 3 then
        return Vector3.new(data[1], data[2], data[3])
    end
    return fallback or Vector3.new(1, 1, 1)
end
-- Resolves entry.mesh to an Enum.MeshType for every decode path. A JSON file
-- saved before meshType existed carries a mesh with an empty MeshId and no
-- type; an empty FileMesh draws nothing (an R6 head turns into an invisible
-- mesh), so the part name picks Head or Torso and anything else becomes a
-- Brick. Numeric tokens and the old Regular/Box names are accepted too,
-- because Enum.MeshType has no item called Regular.
local function modelResolveMeshType(entry)
    local mesh = type(entry) == "table" and entry.mesh
    if type(mesh) ~= "table" then
        return Enum.MeshType.FileMesh
    end
    local wanted = mesh.meshType
    if type(wanted) == "number" then
        for _, item in ipairs(Enum.MeshType:GetEnumItems()) do
            if item.Value == wanted then
                return item
            end
        end
    elseif wanted ~= nil then
        local text = tostring(wanted)
        if text == "Regular" or text == "Box" then
            text = "Brick"
        end
        if text ~= "" then
            local ok, value = pcall(function() return Enum.MeshType[text] end)
            if ok and value then
                return value
            end
        end
    end
    if tostring(mesh.meshId or "") ~= "" then
        return Enum.MeshType.FileMesh
    end
    local name = string.lower(tostring(entry.name or ""))
    if name:find("head", 1, true) then
        return Enum.MeshType.Head
    end
    if name:find("torso", 1, true) then
        return Enum.MeshType.Torso
    end
    return Enum.MeshType.Brick
end
local function modelSafeName(name)
    local text = tostring(name or ""):gsub("[^%w%-_ ]", "_"):gsub("%s+", "_")
    if text == "" then
        text = "build_" .. tostring(game.PlaceId)
    end
    return text:sub(1, 60)
end
local cachedSyncRemote
local function modelSyncRemote()
    -- Imports invoke this remote hundreds of times; resolving the tool chain on
    -- every call was a measurable slice of the import time.
    local cached = cachedSyncRemote
    if cached and cached.Parent then
        return cached
    end
    cachedSyncRemote = nil
    local lp = PlayersService.LocalPlayer
    if not lp then
        return nil
    end
    local tool = lp.Character and lp.Character:FindFirstChild("Building Tools")
    if not tool then
        local backpack = lp:FindFirstChild("Backpack")
        tool = backpack and backpack:FindFirstChild("Building Tools")
    end
    local api = tool and tool:FindFirstChild("SyncAPI")
    cachedSyncRemote = api and api:FindFirstChild("ServerEndpoint") or nil
    return cachedSyncRemote
end
local BUILD_TOOL_NAME = "Building Tools"
-- Import goes through the server build remotes, so a server-sided "Building
-- Tools" tool has to exist. It is equipped on demand (exactly one copy) and the
-- caller waits for SyncAPI to replicate before giving up.
local function modelEnsureBuildTool(timeout)
    local lp = PlayersService.LocalPlayer
    if not lp then
        return nil, "no local player"
    end
    local character = lp.Character
    local equipped = character and character:FindFirstChild(BUILD_TOOL_NAME)
    if equipped then
        if modelSyncRemote() then
            return equipped
        end
        -- The tool can replicate before its SyncAPI remote does. Wait for it
        -- instead of failing an import just because the tool was already held.
        local equippedDeadline = os.clock() + (timeout or 3)
        repeat
            if modelSyncRemote() then
                return equipped
            end
            task.wait(0.1)
        until os.clock() > equippedDeadline
        return nil, "Building Tools equipped but SyncAPI never appeared (server-sided build tool required)"
    end
    local backpack = lp:FindFirstChild("Backpack")
    local tool = backpack and backpack:FindFirstChild(BUILD_TOOL_NAME)
    if not tool then
        return nil, "no server-sided Building Tools in your inventory (backpack)"
    end
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    if not humanoid then
        return nil, "no character to equip Building Tools on"
    end
    local copies = 0
    for _, item in ipairs(character:GetChildren()) do
        if item:IsA("Tool") and item.Name == BUILD_TOOL_NAME then
            copies = copies + 1
        end
    end
    if copies == 0 then
        local ok, err = pcall(humanoid.EquipTool, humanoid, tool)
        if not ok then
            return nil, "could not equip Building Tools: " .. tostring(err)
        end
    end
    local deadline = os.clock() + (timeout or 3)
    repeat
        if modelSyncRemote() then
            return tool
        end
        task.wait(0.1)
    until os.clock() > deadline
    return nil, "Building Tools equipped but SyncAPI never appeared (server-sided build tool required)"
end
local function modelInvoke(action, ...)
    local remote = modelSyncRemote()
    if not remote then
        return nil, "Building Tools not found (equip the build tool)"
    end
    local ok, result = pcall(remote.InvokeServer, remote, action, ...)
    if not ok then
        return nil, tostring(result)
    end
    return result
end
local function modelEnsureFolder()
    if type(makefolder) == "function" then
        pcall(makefolder, MODEL_FOLDER)
    end
end
local function modelWorkspaceFolder()
    if type(getworkspacefolder) ~= "function" then
        return nil
    end
    local ok, folder = pcall(getworkspacefolder)
    if ok and type(folder) == "string" and folder ~= "" then
        return folder
    end
    return nil
end
local function modelKindOf(part)
    if part:IsA("TrussPart") then
        return "Truss"
    end
    if part:IsA("CornerWedgePart") then
        return "Corner"
    end
    if part:IsA("WedgePart") then
        return "Wedge"
    end
    if part:IsA("VehicleSeat") then
        return "Vehicle Seat"
    end
    if part:IsA("Seat") then
        return "Seat"
    end
    if part:IsA("Part") then
        if part.Shape == Enum.PartType.Ball then
            return "Ball"
        end
        if part.Shape == Enum.PartType.Cylinder then
            return "Cylinder"
        end
        if part.Shape == Enum.PartType.Wedge then
            return "Wedge"
        end
        if part.Shape == Enum.PartType.CornerWedge then
            return "Corner"
        end
    end
    return "Normal"
end
-- RBXM uses the same build entries as the JSON backup, but packs them into
-- Roblox's binary model format. Export is deliberately uncompressed: every
-- chunk gets a zero compressed length, which the Studio deserializer accepts
-- and which avoids shipping a compressor to mobile executors. Import still
-- understands the LZ4 chunks that Studio normally writes.
local RBXM_MAGIC = string.char(0x3C, 0x72, 0x6F, 0x62, 0x6C, 0x6F, 0x78, 0x21, 0x89, 0xFF, 0x0D, 0x0A, 0x1A, 0x0A)
local RBXM_MAX_BYTES = 32 * 1024 * 1024
local RBXM_TYPE = {
    String = 0x01, Bool = 0x02, Int = 0x03, Float = 0x04, Double = 0x05,
    UDim = 0x06, UDim2 = 0x07, Ray = 0x08, Faces = 0x09, Axes = 0x0A,
    BrickColor = 0x0B, Color3 = 0x0C, Vector2 = 0x0D, Vector3 = 0x0E,
    Vector2int16 = 0x0F, CFrame = 0x10, CFrameQuat = 0x11, Enum = 0x12,
    Ref = 0x13, Vector3int16 = 0x14, NumberSequence = 0x15,
    ColorSequence = 0x16, NumberRange = 0x17, Rect = 0x18,
    PhysicalProperties = 0x19, Color3uint8 = 0x1A, Int64 = 0x1B,
    SharedString = 0x1C, Optional = 0x1E, UniqueId = 0x1F, Font = 0x20,
}
local RBXM_ROTATIONS = {
    [0x02] = {1,0,0, 0,1,0, 0,0,1}, [0x03] = {1,0,0, 0,0,-1, 0,1,0},
    [0x05] = {1,0,0, 0,-1,0, 0,0,-1}, [0x06] = {1,0,0, 0,0,1, 0,-1,0},
    [0x07] = {0,1,0, 1,0,0, 0,0,-1}, [0x09] = {0,0,1, 1,0,0, 0,1,0},
    [0x0A] = {0,-1,0, 1,0,0, 0,0,1}, [0x0C] = {0,0,-1, 1,0,0, 0,-1,0},
    [0x0D] = {0,1,0, 0,0,1, 1,0,0}, [0x0E] = {0,0,-1, 0,1,0, 1,0,0},
    [0x10] = {0,-1,0, 0,0,-1, 1,0,0}, [0x11] = {0,0,1, 0,-1,0, 1,0,0},
    [0x14] = {-1,0,0, 0,1,0, 0,0,-1}, [0x15] = {-1,0,0, 0,0,1, 0,1,0},
    [0x17] = {-1,0,0, 0,-1,0, 0,0,1}, [0x18] = {-1,0,0, 0,0,-1, 0,-1,0},
    [0x19] = {0,1,0, -1,0,0, 0,0,1}, [0x1B] = {0,0,-1, -1,0,0, 0,1,0},
    [0x1C] = {0,-1,0, -1,0,0, 0,0,-1}, [0x1E] = {0,0,1, -1,0,0, 0,-1,0},
    [0x1F] = {0,1,0, 0,0,-1, -1,0,0}, [0x20] = {0,0,1, 0,1,0, -1,0,0},
    [0x22] = {0,-1,0, 0,0,1, -1,0,0}, [0x23] = {0,0,-1, 0,-1,0, -1,0,0},
}
local function rbxmU32BEString(value)
    value = value % 4294967296
    return string.char(
        math.floor(value / 16777216) % 256,
        math.floor(value / 65536) % 256,
        math.floor(value / 256) % 256,
        value % 256
    )
end
local function rbxmZigzag32(value)
    value = value % 4294967296
    local shifted = bit32.lshift(value, 1)
    local sign = value >= 2147483648 and 0xFFFFFFFF or 0
    return bit32.bxor(shifted, sign)
end
local function rbxmUnzigzag32(value)
    local decoded = bit32.rshift(value, 1)
    if bit32.band(value, 1) == 1 then
        decoded = bit32.bnot(decoded)
    end
    if decoded >= 2147483648 then
        decoded = decoded - 4294967296
    end
    return decoded
end
local function rbxmF32LE(value)
    local temp = buffer.create(4)
    buffer.writef32(temp, 0, value)
    return buffer.readstring(temp, 0, 4)
end
local function rbxmF64LE(value)
    local temp = buffer.create(8)
    buffer.writef64(temp, 0, value)
    return buffer.readstring(temp, 0, 8)
end
local function rbxmRotatedF32(value)
    local temp = buffer.create(4)
    buffer.writef32(temp, 0, value)
    local bits = buffer.readu32(temp, 0)
    bits = bit32.bor(bit32.lshift(bits, 1), bit32.rshift(bits, 31))
    return rbxmU32BEString(bits)
end
local function rbxmVector3Raw(vector)
    return rbxmRotatedF32(vector.X) .. rbxmRotatedF32(vector.Y) .. rbxmRotatedF32(vector.Z)
end
local function rbxmColor3Raw(color)
    local r = math.floor(math.max(0, math.min(255, color.R * 255 + 0.5)))
    local g = math.floor(math.max(0, math.min(255, color.G * 255 + 0.5)))
    local b = math.floor(math.max(0, math.min(255, color.B * 255 + 0.5)))
    return string.char(r, g, b)
end
local function rbxmWriter()
    local data = buffer.create(4096)
    local length = 0
    local api = {}
    local function reserve(count)
        if length + count <= buffer.len(data) then
            return
        end
        local capacity = math.max(buffer.len(data) * 2, length + count + 1024)
        local grown = buffer.create(capacity)
        buffer.copy(grown, 0, data, 0, length)
        data = grown
    end
    function api:u8(value)
        reserve(1)
        buffer.writeu8(data, length, value % 256)
        length = length + 1
    end
    function api:u16le(value)
        value = value % 65536
        self:u8(value % 256)
        self:u8(math.floor(value / 256) % 256)
    end
    function api:u32le(value)
        value = value % 4294967296
        self:u8(value % 256)
        self:u8(math.floor(value / 256) % 256)
        self:u8(math.floor(value / 65536) % 256)
        self:u8(math.floor(value / 16777216) % 256)
    end
    function api:i32le(value)
        self:u32le(value % 4294967296)
    end
    function api:u32be(value)
        self:raw(rbxmU32BEString(value))
    end
    function api:f32le(value)
        self:raw(rbxmF32LE(value))
    end
    function api:f64le(value)
        self:raw(rbxmF64LE(value))
    end
    function api:raw(value)
        local count = #value
        reserve(count)
        buffer.writestring(data, length, value)
        length = length + count
    end
    function api:str(value)
        value = tostring(value or "")
        self:u32le(#value)
        self:raw(value)
    end
    function api:finish()
        return buffer.readstring(data, 0, length)
    end
    return api
end
local function rbxmWriteInterleaved(writer, raws, stride)
    for plane = 1, stride do
        for index = 1, #raws do
            writer:u8(string.byte(raws[index], plane))
        end
    end
end
local function rbxmWriteProperty(writer, typeId, values)
    local count = #values
    if typeId == RBXM_TYPE.String then
        for index = 1, count do writer:str(values[index]) end
    elseif typeId == RBXM_TYPE.Bool then
        for index = 1, count do writer:u8(values[index] and 1 or 0) end
    elseif typeId == RBXM_TYPE.Float then
        local raws = {}
        for index = 1, count do raws[index] = rbxmRotatedF32(values[index]) end
        rbxmWriteInterleaved(writer, raws, 4)
    elseif typeId == RBXM_TYPE.Double then
        for index = 1, count do writer:f64le(values[index]) end
    elseif typeId == RBXM_TYPE.Color3uint8 then
        local raws = {}
        for index = 1, count do raws[index] = rbxmColor3Raw(values[index]) end
        rbxmWriteInterleaved(writer, raws, 3)
    elseif typeId == RBXM_TYPE.Vector3 then
        local raws = {}
        for index = 1, count do raws[index] = rbxmVector3Raw(values[index]) end
        rbxmWriteInterleaved(writer, raws, 12)
    elseif typeId == RBXM_TYPE.Color3 then
        local raws = {}
        for index = 1, count do
            local color = values[index]
            raws[index] = rbxmRotatedF32(color.R) .. rbxmRotatedF32(color.G) .. rbxmRotatedF32(color.B)
        end
        rbxmWriteInterleaved(writer, raws, 12)
    elseif typeId == RBXM_TYPE.Enum then
        local raws = {}
        for index = 1, count do raws[index] = rbxmU32BEString(values[index]) end
        rbxmWriteInterleaved(writer, raws, 4)
    elseif typeId == RBXM_TYPE.CFrame then
        for index = 1, count do
            local cframe = values[index]
            local _, _, _, r00, r01, r02, r10, r11, r12, r20, r21, r22 = cframe:GetComponents()
            writer:u8(0)
            writer:f32le(r00); writer:f32le(r01); writer:f32le(r02)
            writer:f32le(r10); writer:f32le(r11); writer:f32le(r12)
            writer:f32le(r20); writer:f32le(r21); writer:f32le(r22)
        end
        local raws = {}
        for index = 1, count do raws[index] = rbxmVector3Raw(values[index].Position) end
        rbxmWriteInterleaved(writer, raws, 12)
    else
        error("RBXM writer cannot encode property type " .. tostring(typeId))
    end
end
local function rbxmNewInstance(className, name)
    return { className = className, name = name or className, props = {}, children = {} }
end
local function rbxmSet(instance, name, typeId, value)
    instance.props[name] = { typeId = typeId, value = value }
end
local function rbxmSetEnum(instance, name, enumType, value, fallback)
    local item = modelEnum(enumType, value, fallback)
    if item then
        rbxmSet(instance, name, RBXM_TYPE.Enum, item.Value)
    end
end
local function rbxmClassForEntry(entry)
    local kind = tostring(entry.kind or "Normal")
    if entry.className == "MeshPart" and type(entry.mesh) == "table" then return "MeshPart" end
    if entry.className == "TrussPart" or kind == "Truss" then return "TrussPart" end
    if kind == "Wedge" then return "WedgePart" end
    if kind == "Corner" then return "CornerWedgePart" end
    if kind == "Seat" then return "Seat" end
    if kind == "Vehicle Seat" then return "VehicleSeat" end
    return "Part"
end
local function rbxmBuildPartInstance(entry)
    local className = rbxmClassForEntry(entry)
    local instance = rbxmNewInstance(className, tostring(entry.name or "Part"))
    rbxmSet(instance, "CFrame", RBXM_TYPE.CFrame, modelDecodeCFrame(entry.cframe))
    rbxmSet(instance, "size", RBXM_TYPE.Vector3, modelDecodeVector(entry.size, Vector3.new(1, 1, 1)))
    rbxmSet(instance, "Color3uint8", RBXM_TYPE.Color3uint8, modelDecodeColor(entry.color))
    rbxmSetEnum(instance, "Material", Enum.Material, entry.material, Enum.Material.Plastic)
    rbxmSet(instance, "MaterialVariant", RBXM_TYPE.String, tostring(entry.materialVariant or ""))
    rbxmSet(instance, "Transparency", RBXM_TYPE.Float, tonumber(entry.transparency) or 0)
    rbxmSet(instance, "Reflectance", RBXM_TYPE.Float, tonumber(entry.reflectance) or 0)
    rbxmSet(instance, "Anchored", RBXM_TYPE.Bool, entry.anchored ~= false)
    rbxmSet(instance, "CanCollide", RBXM_TYPE.Bool, entry.canCollide ~= false)
    rbxmSet(instance, "Massless", RBXM_TYPE.Bool, entry.massless == true)
    rbxmSet(instance, "CastShadow", RBXM_TYPE.Bool, entry.castShadow ~= false)
    local surfaces = entry.surfaces or {}
    rbxmSetEnum(instance, "TopSurface", Enum.SurfaceType, surfaces.top, Enum.SurfaceType.Smooth)
    rbxmSetEnum(instance, "BottomSurface", Enum.SurfaceType, surfaces.bottom, Enum.SurfaceType.Smooth)
    rbxmSetEnum(instance, "LeftSurface", Enum.SurfaceType, surfaces.left, Enum.SurfaceType.Smooth)
    rbxmSetEnum(instance, "RightSurface", Enum.SurfaceType, surfaces.right, Enum.SurfaceType.Smooth)
    rbxmSetEnum(instance, "FrontSurface", Enum.SurfaceType, surfaces.front, Enum.SurfaceType.Smooth)
    rbxmSetEnum(instance, "BackSurface", Enum.SurfaceType, surfaces.back, Enum.SurfaceType.Smooth)
    if className == "Part" then
        local shapeName = tostring(entry.shape or "")
        if shapeName == "" then
            local kind = tostring(entry.kind or "Normal")
            if kind == "Ball" or kind == "Cylinder" or kind == "Wedge" or kind == "Corner" then
                shapeName = kind
            end
        end
        if shapeName == "" then shapeName = "Block" end
        rbxmSetEnum(instance, "shape", Enum.PartType, shapeName, Enum.PartType.Block)
    elseif className == "MeshPart" then
        local mesh = entry.mesh or {}
        rbxmSet(instance, "MeshId", RBXM_TYPE.String, tostring(mesh.meshId or ""))
        rbxmSet(instance, "TextureID", RBXM_TYPE.String, tostring(mesh.textureId or ""))
    end
    if className ~= "MeshPart" and type(entry.mesh) == "table" then
        local mesh = rbxmNewInstance("SpecialMesh", "Mesh")
        rbxmSet(mesh, "MeshType", RBXM_TYPE.Enum, modelResolveMeshType(entry).Value)
        rbxmSet(mesh, "MeshId", RBXM_TYPE.String, tostring(entry.mesh.meshId or ""))
        rbxmSet(mesh, "TextureId", RBXM_TYPE.String, tostring(entry.mesh.textureId or ""))
        rbxmSet(mesh, "Scale", RBXM_TYPE.Vector3, modelDecodeVector(entry.mesh.scale, Vector3.new(1, 1, 1)))
        rbxmSet(mesh, "Offset", RBXM_TYPE.Vector3, modelDecodeVector(entry.mesh.offset, Vector3.new()))
        rbxmSet(mesh, "VertexColor", RBXM_TYPE.Vector3, modelDecodeVertexColor(entry.mesh.vertexColor))
        mesh.parent = instance
        instance.children[#instance.children + 1] = mesh
    end
    for _, light in ipairs(entry.lights or {}) do
        local lightType = tostring(light.lightType or "PointLight")
        if lightType == "PointLight" or lightType == "SpotLight" or lightType == "SurfaceLight" then
            local child = rbxmNewInstance(lightType, lightType)
            rbxmSet(child, "Color", RBXM_TYPE.Color3, modelDecodeColor(light.color))
            rbxmSet(child, "Brightness", RBXM_TYPE.Float, tonumber(light.brightness) or 1)
            rbxmSet(child, "Range", RBXM_TYPE.Float, tonumber(light.range) or 8)
            rbxmSet(child, "Shadows", RBXM_TYPE.Bool, light.shadows == true)
            if lightType == "SpotLight" then
                rbxmSet(child, "Angle", RBXM_TYPE.Float, tonumber(light.angle) or 90)
            elseif lightType == "SurfaceLight" then
                rbxmSet(child, "Angle", RBXM_TYPE.Float, tonumber(light.angle) or 90)
                rbxmSetEnum(child, "Face", Enum.NormalId, light.face, Enum.NormalId.Front)
            end
            child.parent = instance
            instance.children[#instance.children + 1] = child
        end
    end
    for _, decoration in ipairs(entry.decorations or {}) do
        local kind = tostring(decoration.decorationType or "Fire")
        if kind == "Fire" or kind == "Smoke" or kind == "Sparkles" then
            local child = rbxmNewInstance(kind, kind)
            rbxmSet(child, "Color", RBXM_TYPE.Color3, modelDecodeColor(decoration.color))
            if kind == "Fire" then
                rbxmSet(child, "SecondaryColor", RBXM_TYPE.Color3, modelDecodeColor(decoration.secondaryColor))
                rbxmSet(child, "Size", RBXM_TYPE.Float, tonumber(decoration.size) or 5)
                rbxmSet(child, "Heat", RBXM_TYPE.Float, tonumber(decoration.heat) or 9)
            elseif kind == "Smoke" then
                rbxmSet(child, "Size", RBXM_TYPE.Float, tonumber(decoration.size) or 1)
                rbxmSet(child, "Opacity", RBXM_TYPE.Float, tonumber(decoration.opacity) or 0.5)
                rbxmSet(child, "RiseVelocity", RBXM_TYPE.Float, tonumber(decoration.riseVelocity) or 1)
            else
                rbxmSet(child, "SparkleColor", RBXM_TYPE.Color3, modelDecodeColor(decoration.sparkleColor))
            end
            child.parent = instance
            instance.children[#instance.children + 1] = child
        end
    end
    for _, texture in ipairs(entry.textures or {}) do
        local kind = tostring(texture.textureType or "Decal")
        if kind == "Decal" or kind == "Texture" then
            local child = rbxmNewInstance(kind, kind)
            rbxmSetEnum(child, "Face", Enum.NormalId, texture.face, Enum.NormalId.Front)
            rbxmSet(child, "Texture", RBXM_TYPE.String, tostring(texture.texture or ""))
            rbxmSet(child, "Transparency", RBXM_TYPE.Float, tonumber(texture.transparency) or 0)
            if kind == "Texture" then
                rbxmSet(child, "StudsPerTileU", RBXM_TYPE.Float, tonumber(texture.studsPerTileU) or 0)
                rbxmSet(child, "StudsPerTileV", RBXM_TYPE.Float, tonumber(texture.studsPerTileV) or 0)
            end
            child.parent = instance
            instance.children[#instance.children + 1] = child
        end
    end
    return instance
end
local function rbxmEncodeWorkspace(entries, exportName)
    local root = rbxmNewInstance("Model", tostring(exportName or "MAS Export"))
    local instances, classMap, classOrder = {}, {}, {}
    local function register(instance, parent)
        instance.parent = parent
        instance.id = #instances
        instances[#instances + 1] = instance
        local list = classMap[instance.className]
        if not list then
            list = {}
            classMap[instance.className] = list
            classOrder[#classOrder + 1] = instance.className
        end
        list[#list + 1] = instance
        for _, child in ipairs(instance.children) do
            register(child, instance)
        end
    end
    register(root, nil)
    for index, entry in ipairs(entries or {}) do
        if type(entry) == "table" then
            local part = rbxmBuildPartInstance(entry)
            root.children[#root.children + 1] = part
            register(part, root)
        end
        if index % 200 == 0 then task.wait() end
    end
    table.sort(classOrder)
    local classIds = {}
    for id, className in ipairs(classOrder) do classIds[className] = id - 1 end
    local writer = rbxmWriter()
    writer:raw(RBXM_MAGIC)
    writer:u16le(0)
    writer:u32le(#classOrder)
    writer:u32le(#instances)
    for _ = 1, 8 do writer:u8(0) end
    local function refs(target, values)
        local previous, raws = 0, {}
        for index = 1, #values do
            raws[index] = rbxmU32BEString(rbxmZigzag32(values[index] - previous))
            previous = values[index]
        end
        rbxmWriteInterleaved(target, raws, 4)
    end
    local function chunk(name, payload)
        writer:raw(name)
        writer:u32le(0)
        writer:u32le(#payload)
        writer:u32le(0)
        writer:raw(payload)
    end
    for _, className in ipairs(classOrder) do
        local list = classMap[className]
        local ids = {}
        for index, instance in ipairs(list) do ids[index] = instance.id end
        local payload = rbxmWriter()
        payload:i32le(classIds[className])
        payload:str(className)
        payload:u8(0)
        payload:u32le(#ids)
        local previous, raws = 0, {}
        for index = 1, #ids do
            raws[index] = rbxmU32BEString(rbxmZigzag32(ids[index] - previous))
            previous = ids[index]
        end
        rbxmWriteInterleaved(payload, raws, 4)
        chunk("INST", payload:finish())
    end
    for _, className in ipairs(classOrder) do
        local list = classMap[className]
        local propertyNames, seen = {}, { Name = true }
        propertyNames[1] = "Name"
        for _, instance in ipairs(list) do
            for name in pairs(instance.props) do
                if not seen[name] then
                    seen[name] = true
                    propertyNames[#propertyNames + 1] = name
                end
            end
        end
        table.sort(propertyNames)
        for _, propertyName in ipairs(propertyNames) do
            local typeId
            if propertyName ~= "Name" then
                for _, instance in ipairs(list) do
                    local descriptor = instance.props[propertyName]
                    if descriptor then
                        typeId = descriptor.typeId
                        break
                    end
                end
            end
            if not typeId then typeId = RBXM_TYPE.String end
            local values = {}
            for index, instance in ipairs(list) do
                if propertyName == "Name" then
                    values[index] = instance.name
                else
                    local descriptor = instance.props[propertyName]
                    if descriptor then
                        values[index] = descriptor.value
                    elseif typeId == RBXM_TYPE.String then
                        values[index] = ""
                    elseif typeId == RBXM_TYPE.Bool then
                        values[index] = false
                    elseif typeId == RBXM_TYPE.Vector3 then
                        values[index] = Vector3.new()
                    elseif typeId == RBXM_TYPE.CFrame then
                        values[index] = CFrame.new()
                    elseif typeId == RBXM_TYPE.Color3 or typeId == RBXM_TYPE.Color3uint8 then
                        values[index] = Color3.new(1, 1, 1)
                    else
                        values[index] = 0
                    end
                end
            end
            local payload = rbxmWriter()
            payload:i32le(classIds[className])
            payload:str(propertyName)
            payload:u8(typeId)
            rbxmWriteProperty(payload, typeId, values)
            chunk("PROP", payload:finish())
        end
    end
    local childIds, parentIds = {}, {}
    for _, instance in ipairs(instances) do
        if instance.parent then
            childIds[#childIds + 1] = instance.id
            parentIds[#parentIds + 1] = instance.parent.id
        end
    end
    local parentPayload = rbxmWriter()
    parentPayload:u8(0)
    parentPayload:u32le(#childIds)
    refs(parentPayload, childIds)
    refs(parentPayload, parentIds)
    chunk("PRNT", parentPayload:finish())
    chunk("END\0", "</roblox>")
    local encoded = writer:finish()
    if #encoded > RBXM_MAX_BYTES then
        return nil, "RBXM is too large for the mobile executor (" .. tostring(math.floor(#encoded / 1024)) .. " KB)"
    end
    return encoded, #instances
end
local function rbxmReader(data)
    local source = buffer.fromstring(data)
    local position, size = 0, buffer.len(source)
    local api = {}
    function api:remaining()
        return size - position
    end
    function api:u8()
        if position + 1 > size then error("unexpected end of RBXM data") end
        local value = buffer.readu8(source, position)
        position = position + 1
        return value
    end
    function api:u16le()
        local a, b = self:u8(), self:u8()
        return a + b * 256
    end
    function api:u32le()
        local a, b, c, d = self:u8(), self:u8(), self:u8(), self:u8()
        return a + b * 256 + c * 65536 + d * 16777216
    end
    function api:i32le()
        local value = self:u32le()
        if value >= 2147483648 then value = value - 4294967296 end
        return value
    end
    function api:u32be()
        local a, b, c, d = self:u8(), self:u8(), self:u8(), self:u8()
        return a * 16777216 + b * 65536 + c * 256 + d
    end
    function api:f32le()
        local raw = self:raw(4)
        local temp = buffer.fromstring(raw)
        return buffer.readf32(temp, 0)
    end
    function api:f64le()
        local raw = self:raw(8)
        local temp = buffer.fromstring(raw)
        return buffer.readf64(temp, 0)
    end
    function api:raw(count)
        if count < 0 or position + count > size then error("truncated RBXM data") end
        local value = buffer.readstring(source, position, count)
        position = position + count
        return value
    end
    function api:str()
        return self:raw(self:u32le())
    end
    return api
end
local function rbxmU32BEFromRaw(raw)
    local a, b, c, d = string.byte(raw, 1, 4)
    return a * 16777216 + b * 65536 + c * 256 + d
end
local function rbxmDecodeRotatedF32(raw)
    local bits = rbxmU32BEFromRaw(raw)
    bits = bit32.bor(bit32.rshift(bits, 1), bit32.lshift(bits, 31))
    local temp = buffer.create(4)
    buffer.writeu32(temp, 0, bits)
    return buffer.readf32(temp, 0)
end
local function rbxmReadInterleaved(reader, count, stride)
    local planes = {}
    for plane = 1, stride do planes[plane] = reader:raw(count) end
    local values = {}
    for index = 1, count do
        local bytes = {}
        for plane = 1, stride do bytes[plane] = string.sub(planes[plane], index, index) end
        values[index] = table.concat(bytes)
    end
    return values
end
local function rbxmReadReferences(reader, count)
    local raws = rbxmReadInterleaved(reader, count, 4)
    local values, previous = {}, 0
    for index = 1, count do
        previous = previous + rbxmUnzigzag32(rbxmU32BEFromRaw(raws[index]))
        values[index] = previous
    end
    return values
end
local function rbxmLz4Decompress(data, expected)
    if expected < 0 or expected > RBXM_MAX_BYTES then
        error("RBXM chunk is too large")
    end
    local source = buffer.fromstring(data)
    local sourceSize = buffer.len(source)
    local output = buffer.create(expected)
    local inputPosition, outputPosition = 0, 0
    while inputPosition < sourceSize do
        local token = buffer.readu8(source, inputPosition)
        inputPosition = inputPosition + 1
        local literals = math.floor(token / 16)
        if literals == 15 then
            while true do
                if inputPosition >= sourceSize then error("truncated LZ4 literals") end
                local extra = buffer.readu8(source, inputPosition)
                inputPosition = inputPosition + 1
                literals = literals + extra
                if extra ~= 255 then break end
            end
        end
        if literals > 0 then
            if inputPosition + literals > sourceSize or outputPosition + literals > expected then
                error("LZ4 literal overrun")
            end
            buffer.copy(output, outputPosition, source, inputPosition, literals)
            inputPosition = inputPosition + literals
            outputPosition = outputPosition + literals
        end
        if inputPosition >= sourceSize then break end
        if inputPosition + 2 > sourceSize then error("truncated LZ4 offset") end
        local offset = buffer.readu8(source, inputPosition) + buffer.readu8(source, inputPosition + 1) * 256
        inputPosition = inputPosition + 2
        local match = token % 16
        if match == 15 then
            while true do
                if inputPosition >= sourceSize then error("truncated LZ4 match") end
                local extra = buffer.readu8(source, inputPosition)
                inputPosition = inputPosition + 1
                match = match + extra
                if extra ~= 255 then break end
            end
        end
        match = match + 4
        if offset == 0 or offset > outputPosition then error("invalid LZ4 offset") end
        if outputPosition + match > expected then error("LZ4 output overrun") end
        for _ = 1, match do
            buffer.writeu8(output, outputPosition, buffer.readu8(output, outputPosition - offset))
            outputPosition = outputPosition + 1
        end
    end
    if outputPosition ~= expected then error("LZ4 size mismatch") end
    return buffer.readstring(output, 0, expected)
end
local function rbxmChunkPayload(payload, compressedLength, uncompressedLength)
    if compressedLength == 0 then
        return payload
    end
    if payload:sub(1, 4) == string.char(0x28, 0xB5, 0x2F, 0xFD) then
        error("RBXM uses Zstd compression; re-save it with Studio or use a JSON backup")
    end
    return rbxmLz4Decompress(payload, uncompressedLength)
end
local function rbxmReadValues(reader, typeId, count, sharedStrings)
    local values = {}
    if typeId == RBXM_TYPE.String then
        for index = 1, count do values[index] = reader:str() end
    elseif typeId == RBXM_TYPE.Bool then
        for index = 1, count do values[index] = reader:u8() ~= 0 end
    elseif typeId == RBXM_TYPE.Int then
        local raws = rbxmReadInterleaved(reader, count, 4)
        for index = 1, count do values[index] = rbxmUnzigzag32(rbxmU32BEFromRaw(raws[index])) end
    elseif typeId == RBXM_TYPE.Float then
        local raws = rbxmReadInterleaved(reader, count, 4)
        for index = 1, count do values[index] = rbxmDecodeRotatedF32(raws[index]) end
    elseif typeId == RBXM_TYPE.Double then
        for index = 1, count do values[index] = reader:f64le() end
    elseif typeId == RBXM_TYPE.UDim then
        local raws = rbxmReadInterleaved(reader, count, 8)
        for index = 1, count do
            local raw = raws[index]
            values[index] = UDim.new(rbxmDecodeRotatedF32(string.sub(raw, 1, 4)), rbxmUnzigzag32(rbxmU32BEFromRaw(string.sub(raw, 5, 8))))
        end
    elseif typeId == RBXM_TYPE.UDim2 then
        local raws = rbxmReadInterleaved(reader, count, 16)
        for index = 1, count do
            local raw = raws[index]
            values[index] = UDim2.new(
                rbxmDecodeRotatedF32(string.sub(raw, 1, 4)), rbxmUnzigzag32(rbxmU32BEFromRaw(string.sub(raw, 5, 8))),
                rbxmDecodeRotatedF32(string.sub(raw, 9, 12)), rbxmUnzigzag32(rbxmU32BEFromRaw(string.sub(raw, 13, 16)))
            )
        end
    elseif typeId == RBXM_TYPE.Ray then
        for index = 1, count do
            local origin = Vector3.new(reader:f32le(), reader:f32le(), reader:f32le())
            local direction = Vector3.new(reader:f32le(), reader:f32le(), reader:f32le())
            values[index] = Ray.new(origin, direction)
        end
    elseif typeId == RBXM_TYPE.Faces or typeId == RBXM_TYPE.Axes then
        for index = 1, count do values[index] = reader:u8() end
    elseif typeId == RBXM_TYPE.BrickColor then
        local raws = rbxmReadInterleaved(reader, count, 4)
        for index = 1, count do values[index] = rbxmU32BEFromRaw(raws[index]) end
    elseif typeId == RBXM_TYPE.Color3 then
        local raws = rbxmReadInterleaved(reader, count, 12)
        for index = 1, count do
            local raw = raws[index]
            values[index] = Color3.new(
                rbxmDecodeRotatedF32(string.sub(raw, 1, 4)),
                rbxmDecodeRotatedF32(string.sub(raw, 5, 8)),
                rbxmDecodeRotatedF32(string.sub(raw, 9, 12))
            )
        end
    elseif typeId == RBXM_TYPE.Vector2 then
        local raws = rbxmReadInterleaved(reader, count, 8)
        for index = 1, count do
            local raw = raws[index]
            values[index] = Vector2.new(rbxmDecodeRotatedF32(string.sub(raw, 1, 4)), rbxmDecodeRotatedF32(string.sub(raw, 5, 8)))
        end
    elseif typeId == RBXM_TYPE.Vector3 then
        local raws = rbxmReadInterleaved(reader, count, 12)
        for index = 1, count do
            local raw = raws[index]
            values[index] = Vector3.new(
                rbxmDecodeRotatedF32(string.sub(raw, 1, 4)),
                rbxmDecodeRotatedF32(string.sub(raw, 5, 8)),
                rbxmDecodeRotatedF32(string.sub(raw, 9, 12))
            )
        end
    elseif typeId == RBXM_TYPE.Vector2int16 then
        for index = 1, count do
            local x, y = reader:u16le(), reader:u16le()
            if x >= 32768 then x = x - 65536 end
            if y >= 32768 then y = y - 65536 end
            values[index] = Vector2.new(x, y)
        end
    elseif typeId == RBXM_TYPE.Vector3int16 then
        for index = 1, count do
            local x, y, z = reader:u16le(), reader:u16le(), reader:u16le()
            if x >= 32768 then x = x - 65536 end
            if y >= 32768 then y = y - 65536 end
            if z >= 32768 then z = z - 65536 end
            values[index] = Vector3.new(x, y, z)
        end
    elseif typeId == RBXM_TYPE.CFrame or typeId == RBXM_TYPE.CFrameQuat then
        local rotations = {}
        for index = 1, count do
            local rotationId = reader:u8()
            if rotationId == 0 then
                if typeId == RBXM_TYPE.CFrameQuat then
                    local qx, qy, qz, qw = reader:f32le(), reader:f32le(), reader:f32le(), reader:f32le()
                    local xx, yy, zz = qx * qx, qy * qy, qz * qz
                    local xy, xz, yz, wx, wy, wz = qx * qy, qx * qz, qy * qz, qw * qx, qw * qy, qw * qz
                    rotations[index] = {
                        1 - 2 * (yy + zz), 2 * (xy - wz), 2 * (xz + wy),
                        2 * (xy + wz), 1 - 2 * (xx + zz), 2 * (yz - wx),
                        2 * (xz - wy), 2 * (yz + wx), 1 - 2 * (xx + yy),
                    }
                else
                    local matrix = {}
                    for component = 1, 9 do matrix[component] = reader:f32le() end
                    rotations[index] = matrix
                end
            else
                rotations[index] = RBXM_ROTATIONS[rotationId] or RBXM_ROTATIONS[0x02]
            end
        end
        local raws = rbxmReadInterleaved(reader, count, 12)
        for index = 1, count do
            local raw = raws[index]
            local position = Vector3.new(
                rbxmDecodeRotatedF32(string.sub(raw, 1, 4)),
                rbxmDecodeRotatedF32(string.sub(raw, 5, 8)),
                rbxmDecodeRotatedF32(string.sub(raw, 9, 12))
            )
            local matrix = rotations[index]
            values[index] = CFrame.new(position.X, position.Y, position.Z,
                matrix[1], matrix[2], matrix[3], matrix[4], matrix[5], matrix[6], matrix[7], matrix[8], matrix[9])
        end
    elseif typeId == RBXM_TYPE.Enum then
        local raws = rbxmReadInterleaved(reader, count, 4)
        for index = 1, count do values[index] = rbxmU32BEFromRaw(raws[index]) end
    elseif typeId == RBXM_TYPE.Ref then
        values = rbxmReadReferences(reader, count)
    elseif typeId == RBXM_TYPE.NumberSequence then
        for index = 1, count do
            local length = reader:u32le()
            for _ = 1, length do reader:f32le(); reader:f32le(); reader:f32le() end
            values[index] = false
        end
    elseif typeId == RBXM_TYPE.ColorSequence then
        for index = 1, count do
            local length = reader:u32le()
            for _ = 1, length do
                reader:f32le(); reader:f32le(); reader:f32le(); reader:f32le(); reader:f32le()
            end
            values[index] = false
        end
    elseif typeId == RBXM_TYPE.NumberRange then
        for index = 1, count do values[index] = NumberRange.new(reader:f32le(), reader:f32le()) end
    elseif typeId == RBXM_TYPE.Rect then
        local raws = rbxmReadInterleaved(reader, count, 16)
        for index = 1, count do
            local raw = raws[index]
            values[index] = Rect.new(
                Vector2.new(rbxmDecodeRotatedF32(string.sub(raw, 1, 4)), rbxmDecodeRotatedF32(string.sub(raw, 5, 8))),
                Vector2.new(rbxmDecodeRotatedF32(string.sub(raw, 9, 12)), rbxmDecodeRotatedF32(string.sub(raw, 13, 16)))
            )
        end
    elseif typeId == RBXM_TYPE.PhysicalProperties then
        for index = 1, count do
            local hasCustom = reader:u8() ~= 0
            if hasCustom then
                for _ = 1, 5 do reader:f32le() end
            end
            values[index] = false
        end
    elseif typeId == RBXM_TYPE.Color3uint8 then
        local raws = rbxmReadInterleaved(reader, count, 3)
        for index = 1, count do
            local r, g, b = string.byte(raws[index], 1, 3)
            values[index] = Color3.fromRGB(r, g, b)
        end
    elseif typeId == RBXM_TYPE.Int64 then
        rbxmReadInterleaved(reader, count, 8)
        for index = 1, count do values[index] = false end
    elseif typeId == RBXM_TYPE.SharedString then
        local raws = rbxmReadInterleaved(reader, count, 4)
        for index = 1, count do
            values[index] = sharedStrings[rbxmU32BEFromRaw(raws[index])] or ""
        end
    elseif typeId == RBXM_TYPE.Optional then
        local nestedType = reader:u8()
        local nested = rbxmReadValues(reader, nestedType, count, sharedStrings)
        for index = 1, count do
            local present = reader:u8() ~= 0
            values[index] = present and nested[index] or false
        end
    elseif typeId == RBXM_TYPE.UniqueId then
        for index = 1, count do reader:raw(16); values[index] = false end
    elseif typeId == RBXM_TYPE.Font then
        for index = 1, count do reader:str(); reader:u16le(); reader:u8(); reader:str(); values[index] = false end
    else
        error("unsupported RBXM property type " .. tostring(typeId))
    end
    return values
end
local function rbxmParse(data)
    local reader = rbxmReader(data)
    if reader:raw(14) ~= RBXM_MAGIC then return nil, "not a binary RBXM file" end
    local version = reader:u16le()
    local classCount = reader:u32le()
    local instanceCount = reader:u32le()
    reader:raw(8)
    local classes, instances, byId, roots = {}, {}, {}, {}
    local sharedStrings = {}
    while reader:remaining() > 0 do
        local chunkName = reader:raw(4)
        local compressedLength = reader:u32le()
        local uncompressedLength = reader:u32le()
        reader:u32le()
        local storedLength = compressedLength > 0 and compressedLength or uncompressedLength
        local payload = reader:raw(storedLength)
        if compressedLength > 0 then
            payload = rbxmChunkPayload(payload, compressedLength, uncompressedLength)
        end
        if chunkName == "INST" then
            local chunk = rbxmReader(payload)
            local classId = chunk:i32le()
            local className = chunk:str()
            chunk:u8()
            local count = chunk:u32le()
            local ids = rbxmReadReferences(chunk, count)
            local list = classes[classId]
            if not list then list = {}; classes[classId] = list end
            for index = 1, count do
                local instance = { id = ids[index], className = className, name = className, props = {}, children = {} }
                list[#list + 1] = instance
                instances[#instances + 1] = instance
                byId[ids[index]] = instance
            end
        elseif chunkName == "PROP" then
            local chunk = rbxmReader(payload)
            local classId = chunk:i32le()
            local propertyName = chunk:str()
            local typeId = chunk:u8()
            local list = classes[classId]
            if not list then error("RBXM property references an unknown class") end
            local values = rbxmReadValues(chunk, typeId, #list, sharedStrings)
            for index, instance in ipairs(list) do instance.props[propertyName] = values[index] end
        elseif chunkName == "PRNT" then
            local chunk = rbxmReader(payload)
            chunk:u8()
            local count = chunk:u32le()
            local childIds = rbxmReadReferences(chunk, count)
            local parentIds = rbxmReadReferences(chunk, count)
            for index = 1, count do
                local child = byId[childIds[index]]
                local parent = byId[parentIds[index]]
                if child and parent then
                    child.parent = parent
                    parent.children[#parent.children + 1] = child
                end
            end
        elseif chunkName == "SSTR" then
            local chunk = rbxmReader(payload)
            chunk:i32le()
            local count = chunk:u32le()
            for index = 1, count do chunk:raw(16); sharedStrings[index] = chunk:str() end
        elseif chunkName == "END\0" then
            break
        end
    end
    for _, instance in ipairs(instances) do
        instance.name = tostring(instance.props.Name or instance.className)
        if not instance.parent then roots[#roots + 1] = instance end
    end
    return { version = version, classCount = classCount, instanceCount = instanceCount, instances = instances, roots = roots, sharedStrings = sharedStrings }
end
local function rbxmProp(instance, ...)
    for _, name in ipairs({ ... }) do
        local value = instance.props[name]
        if value ~= nil then return value end
    end
    return nil
end
local function rbxmEnumItem(enumType, token, fallback)
    if type(token) ~= "number" then return fallback end
    for _, item in ipairs(enumType:GetEnumItems()) do
        if item.Value == token then return item end
    end
    return fallback
end
local function rbxmEnumName(enumType, token, fallback)
    local item = rbxmEnumItem(enumType, token, nil)
    return item and item.Name or fallback
end
local function rbxmPartKind(instance)
    local className = instance.className
    if className == "WedgePart" then return "Wedge" end
    if className == "CornerWedgePart" then return "Corner" end
    if className == "Seat" then return "Seat" end
    if className == "VehicleSeat" then return "Vehicle Seat" end
    if className == "TrussPart" then return "Truss" end
    if className == "Part" then
        local shape = rbxmEnumName(Enum.PartType, rbxmProp(instance, "shape", "Shape"), "Block")
        if shape == "Ball" then return "Ball" end
        if shape == "Cylinder" then return "Cylinder" end
        if shape == "Wedge" then return "Wedge" end
        if shape == "CornerWedge" then return "Corner" end
    end
    return "Normal"
end
local function rbxmEntryFromInstance(instance)
    local className = instance.className
    local cframe = rbxmProp(instance, "CFrame")
    if typeof(cframe) ~= "CFrame" then cframe = CFrame.new() end
    local size = rbxmProp(instance, "Size", "size")
    if typeof(size) ~= "Vector3" then size = Vector3.new(1, 1, 1) end
    local color = rbxmProp(instance, "Color3uint8", "Color", "Color3")
    if typeof(color) ~= "Color3" then color = Color3.new(1, 1, 1) end
    local entry = {
        kind = rbxmPartKind(instance),
        className = className,
        name = instance.name,
        cframe = modelEncodeCFrame(cframe),
        size = modelEncodeVector(size),
        color = modelEncodeColor(color),
        material = rbxmEnumName(Enum.Material, rbxmProp(instance, "Material"), "Plastic"),
        materialVariant = tostring(rbxmProp(instance, "MaterialVariant") or ""),
        transparency = tonumber(rbxmProp(instance, "Transparency")) or 0,
        reflectance = tonumber(rbxmProp(instance, "Reflectance")) or 0,
        anchored = rbxmProp(instance, "Anchored") == true,
        canCollide = rbxmProp(instance, "CanCollide") ~= false,
        massless = rbxmProp(instance, "Massless") == true,
        castShadow = rbxmProp(instance, "CastShadow") ~= false,
        surfaces = {
            top = rbxmEnumName(Enum.SurfaceType, rbxmProp(instance, "TopSurface"), "Smooth"),
            bottom = rbxmEnumName(Enum.SurfaceType, rbxmProp(instance, "BottomSurface"), "Smooth"),
            left = rbxmEnumName(Enum.SurfaceType, rbxmProp(instance, "LeftSurface"), "Smooth"),
            right = rbxmEnumName(Enum.SurfaceType, rbxmProp(instance, "RightSurface"), "Smooth"),
            front = rbxmEnumName(Enum.SurfaceType, rbxmProp(instance, "FrontSurface"), "Smooth"),
            back = rbxmEnumName(Enum.SurfaceType, rbxmProp(instance, "BackSurface"), "Smooth"),
        },
    }
    if className == "Part" then
        entry.shape = rbxmEnumName(Enum.PartType, rbxmProp(instance, "shape", "Shape"), "Block")
    end
    if className == "MeshPart" then
        entry.mesh = {
            -- MeshPart meshes are always asset file meshes; the field is written
            -- anyway so every entry.mesh table has the same shape.
            meshType = "FileMesh",
            meshId = tostring(rbxmProp(instance, "MeshId") or ""),
            textureId = tostring(rbxmProp(instance, "TextureID", "TextureId") or ""),
            scale = { 1, 1, 1 }, offset = { 0, 0, 0 }, vertexColor = { 255, 255, 255 },
        }
    end
    local lights, decorations, textures = {}, {}, {}
    for _, child in ipairs(instance.children) do
        local childClass = child.className
        if childClass == "PointLight" or childClass == "SpotLight" or childClass == "SurfaceLight" then
            local color3 = rbxmProp(child, "Color")
            if typeof(color3) ~= "Color3" then color3 = Color3.new(1, 1, 1) end
            lights[#lights + 1] = {
                lightType = childClass,
                color = modelEncodeColor(color3),
                brightness = tonumber(rbxmProp(child, "Brightness")) or 1,
                range = tonumber(rbxmProp(child, "Range")) or 8,
                shadows = rbxmProp(child, "Shadows") == true,
                angle = tonumber(rbxmProp(child, "Angle")) or 90,
                face = rbxmEnumName(Enum.NormalId, rbxmProp(child, "Face"), "Front"),
            }
        elseif childClass == "Fire" then
            decorations[#decorations + 1] = {
                decorationType = "Fire",
                size = tonumber(rbxmProp(child, "Size")) or 5,
                heat = tonumber(rbxmProp(child, "Heat")) or 9,
                color = modelEncodeColor(rbxmProp(child, "Color") or Color3.new(1, 1, 1)),
                secondaryColor = modelEncodeColor(rbxmProp(child, "SecondaryColor") or Color3.new(1, 1, 1)),
            }
        elseif childClass == "Smoke" then
            decorations[#decorations + 1] = {
                decorationType = "Smoke",
                size = tonumber(rbxmProp(child, "Size")) or 1,
                opacity = tonumber(rbxmProp(child, "Opacity")) or 0.5,
                riseVelocity = tonumber(rbxmProp(child, "RiseVelocity")) or 1,
                color = modelEncodeColor(rbxmProp(child, "Color") or Color3.new(1, 1, 1)),
            }
        elseif childClass == "Sparkles" then
            decorations[#decorations + 1] = {
                decorationType = "Sparkles",
                color = modelEncodeColor(rbxmProp(child, "Color") or Color3.new(1, 1, 1)),
                sparkleColor = modelEncodeColor(rbxmProp(child, "SparkleColor") or Color3.new(1, 1, 1)),
            }
        elseif childClass == "Decal" or childClass == "Texture" then
            textures[#textures + 1] = {
                textureType = childClass,
                face = rbxmEnumName(Enum.NormalId, rbxmProp(child, "Face"), "Front"),
                texture = tostring(rbxmProp(child, "Texture") or ""),
                transparency = tonumber(rbxmProp(child, "Transparency")) or 0,
                studsPerTileU = tonumber(rbxmProp(child, "StudsPerTileU")) or 0,
                studsPerTileV = tonumber(rbxmProp(child, "StudsPerTileV")) or 0,
            }
        elseif childClass == "SurfaceMesh" and className ~= "MeshPart" then
            -- SurfaceMesh has MeshType, not MeshId: the decode side rebuilds it
            -- as a Regular/Box/Wedge/Sphere SpecialMesh with the same Scale.
            entry.mesh = {
                meshType = rbxmEnumName(Enum.MeshType, rbxmProp(child, "MeshType"), "Brick"),
                meshId = "",
                textureId = "",
                scale = { 1, 1, 1 },
                offset = { 0, 0, 0 },
                vertexColor = { 255, 255, 255 },
            }
        elseif childClass == "SpecialMesh" and className ~= "MeshPart" then
            entry.mesh = {
                -- Head and Torso shapes (an R6 head, for example) have no asset
                -- id, so MeshType must be kept or the mesh falls back to an
                -- empty FileMesh and the head does not show after import.
                meshType = rbxmEnumName(Enum.MeshType, rbxmProp(child, "MeshType"), "FileMesh"),
                meshId = tostring(rbxmProp(child, "MeshId") or ""),
                textureId = tostring(rbxmProp(child, "TextureId", "TextureID") or ""),
                scale = modelEncodeVector(rbxmProp(child, "Scale") or Vector3.new(1, 1, 1)),
                offset = modelEncodeVector(rbxmProp(child, "Offset") or Vector3.new()),
                vertexColor = modelEncodeVertexColor(rbxmProp(child, "VertexColor") or Vector3.new(1, 1, 1)),
            }
        elseif childClass == "SpecialMesh" and className == "MeshPart" then
            -- A MeshPart carries a SpecialMesh child it builds itself. Its MeshId
            -- is empty and Scale 1,1,1, so the part's own fields win; but a
            -- scaled one holds a non-unit Scale, and dropping it is what made a
            -- reloaded mesh come back the wrong size. If the MeshPart's own
            -- MeshId or TextureID is empty, the child's copy fills the gap.
            local current = entry.mesh or {
                meshType = "FileMesh", meshId = "", textureId = "",
                scale = { 1, 1, 1 }, offset = { 0, 0, 0 }, vertexColor = { 255, 255, 255 },
            }
            local childMeshId = tostring(rbxmProp(child, "MeshId") or "")
            if current.meshId == "" and childMeshId ~= "" then
                current.meshId = childMeshId
            end
            local childTextureId = tostring(rbxmProp(child, "TextureId", "TextureID") or "")
            if current.textureId == "" and childTextureId ~= "" then
                current.textureId = childTextureId
            end
            local scale = rbxmProp(child, "Scale")
            if typeof(scale) == "Vector3" and (scale.X ~= 1 or scale.Y ~= 1 or scale.Z ~= 1) then
                current.scale = modelEncodeVector(scale)
            end
            entry.mesh = current
        elseif childClass == "StringValue" and child.name == "Inserted" then
            entry.inserted = tostring(rbxmProp(child, "Value") or "")
        end
    end
    if #lights > 0 then entry.lights = lights end
    if #decorations > 0 then entry.decorations = decorations end
    if #textures > 0 then entry.textures = textures end
    return entry
end
local function rbxmIsPartClass(className)
    return className == "Part" or className == "WedgePart" or className == "CornerWedgePart"
        or className == "Seat" or className == "VehicleSeat" or className == "MeshPart"
        or className == "TrussPart" or className == "SpawnLocation"
end
local function rbxmCollectParts(roots)
    local parts, skipped = {}, 0
    local function visit(instance)
        if rbxmIsPartClass(instance.className) then
            local ok, entry = pcall(rbxmEntryFromInstance, instance)
            if ok and entry then parts[#parts + 1] = entry else skipped = skipped + 1 end
        end
        for _, child in ipairs(instance.children) do visit(child) end
    end
    for _, root in ipairs(roots) do visit(root) end
    return parts, skipped
end
local function rbxmDecodeModel(contents)
    if type(contents) ~= "string" then return nil, "RBXM contents are not a string" end
    if #contents > RBXM_MAX_BYTES then return nil, "RBXM is too large for this executor" end
    local ok, parsed, parseError = pcall(rbxmParse, contents)
    if not ok then
        local message = tostring(parsed)
        if message:find("RBXM uses Zstd", 1, true) then return nil, message end
        return nil, "invalid RBXM: " .. message
    end
    if not parsed then return nil, parseError end
    if #parsed.roots == 0 then return nil, "RBXM contains no root instance" end
    local collected, parts, skipped = pcall(rbxmCollectParts, parsed.roots)
    if not collected then
        return nil, "invalid RBXM: " .. tostring(parts)
    end
    if #parts == 0 then return nil, "RBXM contains no supported parts" end
    return {
        format = MODEL_FORMAT,
        sourceFormat = "rbxm",
        rootName = tostring(parsed.roots[1].name or "Model"),
        count = #parts,
        parts = parts,
        skipped = skipped,
    }
end
local function modelEncodePart(part)
    local entry = {
        kind = modelKindOf(part),
        className = part.ClassName,
        name = part.Name,
        cframe = modelEncodeCFrame(part.CFrame),
        size = modelEncodeVector(part.Size),
        color = modelEncodeColor(part.Color),
        material = part.Material.Name,
        materialVariant = part.MaterialVariant,
        transparency = part.Transparency,
        reflectance = part.Reflectance,
        anchored = part.Anchored,
        canCollide = part.CanCollide,
        massless = part.Massless,
        castShadow = part.CastShadow,
    }
    local surfaceOk, surfaces = pcall(function()
        return {
            top = part.TopSurface.Name,
            bottom = part.BottomSurface.Name,
            left = part.LeftSurface.Name,
            right = part.RightSurface.Name,
            front = part.FrontSurface.Name,
            back = part.BackSurface.Name,
        }
    end)
    entry.surfaces = surfaceOk and surfaces or {
        top = "Smooth", bottom = "Smooth", left = "Smooth",
        right = "Smooth", front = "Smooth", back = "Smooth",
    }
    if part:IsA("Part") then
        entry.shape = part.Shape.Name
    end
    if part:IsA("MeshPart") then
        entry.mesh = {
            -- MeshPart meshes are always asset file meshes; the field is written
            -- anyway so every entry.mesh table has the same shape.
            meshType = "FileMesh",
            meshId = part.MeshId,
            textureId = part.TextureID,
            scale = {1, 1, 1},
            offset = {0, 0, 0},
            vertexColor = {255, 255, 255},
        }
    end
    local attributes = {}
    for key, value in pairs(part:GetAttributes()) do
        local valueType = typeof(value)
        if valueType == "string" or valueType == "number" or valueType == "boolean" then
            attributes[key] = value
        end
    end
    if next(attributes) then
        entry.attributes = attributes
    end
    -- Scripts stay in the live workspace. Exported models are shared files, so
    -- the Inserted payload is deliberately never serialized here.
    local lights, decorations, textures = {}, {}, {}
    for _, child in ipairs(part:GetChildren()) do
        if child:IsA("Light") then
            lights[#lights + 1] = {
                lightType = child.ClassName,
                color = modelEncodeColor(child.Color),
                brightness = child.Brightness,
                range = child.Range,
                shadows = child.Shadows,
                angle = child.Angle,
                face = child:IsA("SurfaceLight") and child.Face.Name or nil,
            }
        elseif child:IsA("Fire") then
            decorations[#decorations + 1] = {
                decorationType = "Fire",
                size = child.Size,
                heat = child.Heat,
                color = modelEncodeColor(child.Color),
                secondaryColor = modelEncodeColor(child.SecondaryColor),
            }
        elseif child:IsA("Smoke") then
            decorations[#decorations + 1] = {
                decorationType = "Smoke",
                size = child.Size,
                opacity = child.Opacity,
                riseVelocity = child.RiseVelocity,
                color = modelEncodeColor(child.Color),
            }
        elseif child:IsA("Sparkles") then
            decorations[#decorations + 1] = {
                decorationType = "Sparkles",
                color = modelEncodeColor(child.Color),
                sparkleColor = modelEncodeColor(child.SparkleColor),
            }
        elseif child:IsA("Decal") or child:IsA("Texture") then
            textures[#textures + 1] = {
                textureType = child.ClassName,
                face = child.Face.Name,
                texture = child.Texture,
                transparency = child.Transparency,
                studsPerTileU = child:IsA("Texture") and child.StudsPerTileU or nil,
                studsPerTileV = child:IsA("Texture") and child.StudsPerTileV or nil,
            }
        elseif child:IsA("SpecialMesh") then
            -- FileMesh (a Roblox asset id) and SurfaceMesh (Regular/Box/Wedge/
            -- Sphere) share one property set, so MeshType is stored alongside
            -- the id and the decode side rebuilds whichever one it was.
            local meshType = "FileMesh"
            pcall(function()
                local name = child.MeshType.Name
                if type(name) == "string" then meshType = name end
            end)
            entry.mesh = {
                meshType = meshType,
                meshId = tostring(child.MeshId or ""),
                textureId = tostring(child.TextureId or ""),
                scale = modelEncodeVector(child.Scale),
                offset = modelEncodeVector(child.Offset),
                vertexColor = modelEncodeVertexColor(child.VertexColor),
            }
        end
    end
    if #lights > 0 then entry.lights = lights end
    if #decorations > 0 then entry.decorations = decorations end
    if #textures > 0 then entry.textures = textures end
    return entry
end
-- Only BaseParts are exported. Scripts/LocalScripts are never copied into the
-- model file, and modelEncodePart deliberately omits each part's Inserted source.
local function modelCollectParts()
    local list = {}
    for _, part in ipairs(workspace:GetDescendants()) do
        if part:IsA("BasePart") and not part:IsA("Terrain") and not NS.isGeneratedVisual(part) then
            local ancestorModel = part:FindFirstAncestorOfClass("Model")
            local owner = ancestorModel and PlayersService:GetPlayerFromCharacter(ancestorModel)
            if not owner then
                list[#list + 1] = part
            end
        end
    end
    table.sort(list, function(a, b)
        return a:GetFullName() < b:GetFullName()
    end)
    return list
end
local function modelCollectEntries(progress)
    progress = progress or function() end
    local parts = modelCollectParts()
    local entries, skipped = {}, 0
    local total = #parts
    for index, part in ipairs(parts) do
        local ok, entry = pcall(modelEncodePart, part)
        if ok and entry then
            entries[#entries + 1] = entry
        else
            skipped = skipped + 1
        end
        if index % 25 == 0 or index >= total then
            progress(index, total)
            -- Encoding is pure client work, so the loop never yields on its own
            -- and the status label would jump from nothing to finished.
            if index % 100 == 0 then
                task.wait()
            end
        end
    end
    progress(total, total)
    return entries, skipped
end
local function exportWorkspaceModel(fileName, progress)
    local entries, skipped = modelCollectEntries(progress)
    local payload = {
        format = MODEL_FORMAT,
        placeId = game.PlaceId,
        createdAt = os.time(),
        count = #entries,
        parts = entries,
    }
    local encoded, json = pcall(function()
        return HttpService:JSONEncode(payload)
    end)
    if not encoded or type(json) ~= "string" then
        return nil, "could not encode model: " .. tostring(json)
    end
    if type(writefile) ~= "function" then
        return nil, "executor does not expose writefile"
    end
    modelEnsureFolder()
    local name = modelSafeName(fileName)
    local path = MODEL_FOLDER .. "/" .. name .. ".json"
    local wrote, writeError = pcall(writefile, path, json)
    if not wrote then
        return nil, "write failed: " .. tostring(writeError)
    end
    pcall(writefile, MODEL_FOLDER .. "/last.txt", path)
    return #entries, #json, path, skipped
end
local function exportWorkspaceModelRbxm(fileName, progress)
    local entries, skipped = modelCollectEntries(progress)
    if #entries == 0 then
        return nil, "nothing to export (no parts outside player characters)"
    end
    if type(writefile) ~= "function" then
        return nil, "executor does not expose writefile"
    end
    local name = modelSafeName(fileName)
    local ok, bytes, countOrError = pcall(rbxmEncodeWorkspace, entries, name)
    if not ok then
        return nil, "RBXM encode failed: " .. tostring(bytes)
    end
    if not bytes then
        return nil, tostring(countOrError)
    end
    modelEnsureFolder()
    local path = MODEL_FOLDER .. "/" .. name .. ".rbxm"
    local wrote, writeError = pcall(writefile, path, bytes)
    if not wrote then
        return nil, "write failed: " .. tostring(writeError)
    end
    pcall(writefile, MODEL_FOLDER .. "/last.txt", path)
    return #entries, #bytes, path, skipped
end
local function modelParseOffset(text)
    local x, y, z = tostring(text or ""):match("([%-%d%.]+)%s*,%s*([%-%d%.]+)%s*,%s*([%-%d%.]+)")
    return Vector3.new(tonumber(x) or 0, tonumber(y) or 0, tonumber(z) or 0)
end
local function modelReadText(path)
    if type(readfile) ~= "function" then
        return nil, "executor does not expose readfile"
    end
    local ok, contents = pcall(readfile, path)
    if not ok then
        return nil, "read failed: " .. tostring(contents)
    end
    if typeof(contents) == "buffer" then
        local converted, text = pcall(buffer.tostring, contents)
        if not converted then
            return nil, "read failed: " .. tostring(text)
        end
        contents = text
    end
    return contents
end
-- Games without the MaS build remotes cannot be asked to create parts, so the
-- model is rebuilt with plain client instances. Those parts exist for this
-- session only (the game does not save them), which is what makes an export
-- usable in any other place.
local function modelBuildLocalPart(entry, offset)
    local kind = tostring(entry.kind or "Normal")
    local class = "Part"
    if kind == "Wedge" then
        class = "WedgePart"
    elseif kind == "Corner" then
        class = "CornerWedgePart"
    elseif kind == "Seat" then
        class = "Seat"
    elseif kind == "Vehicle Seat" then
        class = "VehicleSeat"
    end
    local part = Instance.new(class)
    part.Name = tostring(entry.name or "Part")
    part.Size = modelDecodeVector(entry.size, Vector3.new(1, 1, 1))
    part.CFrame = modelDecodeCFrame(entry.cframe) + offset
    part.Color = modelDecodeColor(entry.color)
    part.Material = modelEnum(Enum.Material, entry.material, Enum.Material.Plastic)
    part.MaterialVariant = tostring(entry.materialVariant or "")
    part.Transparency = tonumber(entry.transparency) or 0
    part.Reflectance = tonumber(entry.reflectance) or 0
    part.Anchored = entry.anchored ~= false
    part.CanCollide = entry.canCollide ~= false
    part.Massless = entry.massless == true
    part.CastShadow = entry.castShadow ~= false
    local surfaces = entry.surfaces or {}
    part.TopSurface = modelEnum(Enum.SurfaceType, surfaces.top, Enum.SurfaceType.Smooth)
    part.BottomSurface = modelEnum(Enum.SurfaceType, surfaces.bottom, Enum.SurfaceType.Smooth)
    part.LeftSurface = modelEnum(Enum.SurfaceType, surfaces.left, Enum.SurfaceType.Smooth)
    part.RightSurface = modelEnum(Enum.SurfaceType, surfaces.right, Enum.SurfaceType.Smooth)
    part.FrontSurface = modelEnum(Enum.SurfaceType, surfaces.front, Enum.SurfaceType.Smooth)
    part.BackSurface = modelEnum(Enum.SurfaceType, surfaces.back, Enum.SurfaceType.Smooth)
    if class == "Part" then
        local shape = modelEnum(Enum.PartType, tostring(entry.shape or ""), nil)
        if shape then
            part.Shape = shape
        end
    end
    for key, value in pairs(entry.attributes or {}) do
        local valueType = type(value)
        if type(key) == "string" and (valueType == "string" or valueType == "number" or valueType == "boolean") then
            pcall(function()
                part:SetAttribute(key, value)
            end)
        end
    end
    if type(entry.inserted) == "string" and entry.inserted ~= "" then
        local inserted = Instance.new("StringValue")
        inserted.Name = "Inserted"
        inserted.Value = entry.inserted
        inserted.Parent = part
    end
    if type(entry.mesh) == "table" then
        local mesh = Instance.new("SpecialMesh")
        -- A SurfaceMesh round-trips as a SpecialMesh with the same MeshType and
        -- no asset id; a file mesh keeps its MeshId and TextureId.
        mesh.MeshType = modelResolveMeshType(entry)
        mesh.MeshId = tostring(entry.mesh.meshId or "")
        mesh.TextureId = tostring(entry.mesh.textureId or "")
        mesh.Scale = modelDecodeVector(entry.mesh.scale, Vector3.new(1, 1, 1))
        mesh.Offset = modelDecodeVector(entry.mesh.offset, Vector3.new())
        mesh.VertexColor = modelDecodeVertexColor(entry.mesh.vertexColor)
        mesh.Parent = part
    end
    for _, light in ipairs(entry.lights or {}) do
        local lightType = tostring(light.lightType or "PointLight")
        if lightType == "PointLight" or lightType == "SpotLight" or lightType == "SurfaceLight" then
            local made = Instance.new(lightType)
            made.Color = modelDecodeColor(light.color)
            made.Brightness = tonumber(light.brightness) or 1
            made.Range = tonumber(light.range) or 8
            made.Shadows = light.shadows == true
            if made:IsA("SpotLight") then
                made.Angle = tonumber(light.angle) or 90
            elseif made:IsA("SurfaceLight") then
                made.Angle = tonumber(light.angle) or 90
                made.Face = modelEnum(Enum.NormalId, light.face, Enum.NormalId.Front)
            end
            made.Parent = part
        end
    end
    for _, decoration in ipairs(entry.decorations or {}) do
        local decorationType = tostring(decoration.decorationType or "Fire")
        if decorationType == "Fire" or decorationType == "Smoke" or decorationType == "Sparkles" then
            local made = Instance.new(decorationType)
            if decoration.color then
                made.Color = modelDecodeColor(decoration.color)
            end
            if decoration.secondaryColor and made:IsA("Fire") then
                made.SecondaryColor = modelDecodeColor(decoration.secondaryColor)
            end
            if decoration.sparkleColor and made:IsA("Sparkles") then
                made.SparkleColor = modelDecodeColor(decoration.sparkleColor)
            end
            if decoration.size then
                made.Size = tonumber(decoration.size) or made.Size
            end
            if decoration.heat and made:IsA("Fire") then
                made.Heat = tonumber(decoration.heat) or made.Heat
            end
            if decoration.opacity and made:IsA("Smoke") then
                made.Opacity = tonumber(decoration.opacity) or made.Opacity
            end
            if decoration.riseVelocity and made:IsA("Smoke") then
                made.RiseVelocity = tonumber(decoration.riseVelocity) or made.RiseVelocity
            end
            made.Parent = part
        end
    end
    for _, texture in ipairs(entry.textures or {}) do
        local textureType = tostring(texture.textureType or "Decal")
        if textureType == "Decal" or textureType == "Texture" then
            local made = Instance.new(textureType)
            made.Face = modelEnum(Enum.NormalId, texture.face, Enum.NormalId.Front)
            made.Texture = tostring(texture.texture or "")
            made.Transparency = tonumber(texture.transparency) or 0
            if textureType == "Texture" then
                made.StudsPerTileU = tonumber(texture.studsPerTileU) or 0
                made.StudsPerTileV = tonumber(texture.studsPerTileV) or 0
            end
            made.Parent = part
        end
    end
    return part
end
local function importModelLocally(data, offset, progress)
    offset = offset or Vector3.new()
    progress = progress or function() end
    local model = Instance.new("Model")
    model.Name = "Imported " .. os.date("%H:%M:%S")
    local created, failed = 0, 0
    local total = #data.parts
    for index, entry in ipairs(data.parts) do
        if type(entry) == "table" then
            local ok, part = pcall(modelBuildLocalPart, entry, offset)
            if ok and part then
                part.Parent = model
                created = created + 1
            else
                failed = failed + 1
            end
        else
            failed = failed + 1
        end
        if index % 10 == 0 then
            progress(index, total)
            -- The local rebuild uses no remotes, so nothing yields inside this
            -- loop; without this the status label can never repaint.
            if index % 25 == 0 then
                task.wait()
            end
        end
    end
    progress(total, total)
    if created == 0 then
        model:Destroy()
        return nil, "no parts could be rebuilt"
    end
    model.Parent = workspace
    partsDirty = true
    NS.scheduleVisualRefresh()
    return created, failed, model, skipped
end
-- Runs fn over list with a fixed pool of workers. Every entry is independent,
-- so the only limit is how many calls the build tool will pipeline.
local function modelParallelEach(list, workerCount, fn)
    local nextIndex = 1
    local total = #list
    local workerTotal = math.min(workerCount, math.max(1, total))
    local active = workerTotal
    for _ = 1, workerTotal do
        task.spawn(function()
            local ok = pcall(function()
                while true do
                    local index = nextIndex
                    nextIndex = index + 1
                    local item = list[index]
                    if not item then
                        return
                    end
                    fn(item, index)
                end
            end)
            if not ok then
                nextIndex = math.huge
            end
            active = active - 1
        end)
    end
    while active > 0 do
        task.wait(0.02)
    end
end
-- Position key at a half-stud grid: a re-imported model lands on the exact
-- same CFrames, so equal keys are the duplicates worth skipping.
local function importSpatialKey(position)
    return string.format("%d,%d,%d", math.floor(position.X * 2 + 0.5), math.floor(position.Y * 2 + 0.5), math.floor(position.Z * 2 + 0.5))
end
local function modelDataFromContents(path, contents)
    if type(contents) ~= "string" then
        return nil, "model contents are not a string"
    end
    local lowerPath = string.lower(tostring(path or ""))
    local extension = lowerPath:match("%.([%w]+)$")
    if contents:sub(1, #RBXM_MAGIC) == RBXM_MAGIC then
        return rbxmDecodeModel(contents)
    end
    if extension == "rbxm" then
        return nil, "not a binary RBXM file"
    end
    local decoded, data = pcall(function()
        return HttpService:JSONDecode(contents)
    end)
    if not decoded or type(data) ~= "table" or type(data.parts) ~= "table" then
        return nil, "not a valid model file"
    end
    if data.format ~= MODEL_FORMAT then
        return nil, "unsupported model format"
    end
    for _, entry in ipairs(data.parts) do
        local mesh = type(entry) == "table" and entry.mesh
        if type(mesh) == "table" then
            -- Accept the capitalised names other JSON tools write; the type
            -- resolver then fills in a missing MeshType.
            if mesh.meshType == nil then mesh.meshType = mesh.MeshType end
            if mesh.meshId == nil then mesh.meshId = mesh.MeshId end
            if mesh.textureId == nil then mesh.textureId = mesh.TextureId or mesh.TextureID end
            if mesh.scale == nil then mesh.scale = mesh.Scale end
            if mesh.offset == nil then mesh.offset = mesh.Offset end
            if mesh.vertexColor == nil then mesh.vertexColor = mesh.VertexColor end
        end
    end
    data.sourceFormat = "json"
    return data
end
local function importModelFileImpl(path, offset, progress, options)
    if type(isfile) == "function" then
        local exists = false
        pcall(function()
            exists = isfile(path)
        end)
        if not exists then
            return nil, "file not found: " .. tostring(path)
        end
    end
    local contents, readError = modelReadText(path)
    if not contents then
        return nil, readError
    end
    local data, dataError = modelDataFromContents(path, contents)
    if not data then
        return nil, dataError
    end
    offset = offset or Vector3.new()
    progress = progress or function() end
    options = options or {}
    local skipExisting = options.skipExisting == true
    local skipped = 0
    local existingAt = {}
    if skipExisting then
        for _, part in ipairs(NS.findAllBasePartsRecursive()) do
            existingAt[importSpatialKey(part.Position)] = true
        end
    end
    -- No local fallback any more: importing without the server build tool only
    -- produced client-side parts the server did not know about.
    local buildTool, toolError = modelEnsureBuildTool(3)
    if not buildTool then
        return nil, "import refused: " .. tostring(toolError)
    end
    -- Round trips dominate an import. Creation is the only per-part call left;
    -- names group by value, and every list-based remote below carries a chunk.
    local PROPERTY_BATCH = 96
    local CREATE_WORKERS = 32
    local CHUNK_WORKERS = 8
    local NAME_WORKERS = 8
    local placed = {}
    local partsOnly = {}
    local pending = {}
    local failed = 0
    -- Property syncs are list based and the four sets touch different
    -- properties, so they go out as one burst: four awaits in a row paid four
    -- round trips per batch instead of overlapping them.
    local function flushProperties()
        if #pending == 0 then
            return
        end
        -- Detach before the first yield: another worker must not flush the same
        -- parts or clear the queue while these calls are in flight.
        local batch = pending
        pending = {}
        local resize, color, appearance, behavior = {}, {}, {}, {}
        for _, item in ipairs(batch) do
            local part, entry = item.part, item.entry
            local surfaces = entry.surfaces or {}
            resize[#resize + 1] = {Part = part, Size = modelDecodeVector(entry.size), CFrame = modelDecodeCFrame(entry.cframe) + offset}
            color[#color + 1] = {Part = part, Color = modelDecodeColor(entry.color)}
            appearance[#appearance + 1] = {
                Part = part,
                Material = modelEnum(Enum.Material, entry.material, Enum.Material.Plastic),
                MaterialVariant = tostring(entry.materialVariant or ""),
                Transparency = tonumber(entry.transparency) or 0,
                Reflectance = tonumber(entry.reflectance) or 0,
                TopSurface = modelEnum(Enum.SurfaceType, surfaces.top, Enum.SurfaceType.Smooth),
                BottomSurface = modelEnum(Enum.SurfaceType, surfaces.bottom, Enum.SurfaceType.Smooth),
                LeftSurface = modelEnum(Enum.SurfaceType, surfaces.left, Enum.SurfaceType.Smooth),
                RightSurface = modelEnum(Enum.SurfaceType, surfaces.right, Enum.SurfaceType.Smooth),
                FrontSurface = modelEnum(Enum.SurfaceType, surfaces.front, Enum.SurfaceType.Smooth),
                BackSurface = modelEnum(Enum.SurfaceType, surfaces.back, Enum.SurfaceType.Smooth),
            }
            behavior[#behavior + 1] = {
                Part = part,
                Anchored = entry.anchored ~= false,
                CanCollide = entry.canCollide ~= false,
                Massless = entry.massless == true,
                CastShadow = entry.castShadow ~= false,
            }
        end
        local outstanding = 4
        local function finishedOne()
            outstanding -= 1
        end
        task.spawn(function()
            pcall(modelInvoke, "SyncResize1", resize)
            finishedOne()
        end)
        task.spawn(function()
            pcall(modelInvoke, "SyncColor1", color)
            finishedOne()
        end)
        task.spawn(function()
            pcall(modelInvoke, "SyncAppearance1", appearance)
            finishedOne()
        end)
        task.spawn(function()
            pcall(modelInvoke, "SyncBehavior1", behavior)
            finishedOne()
        end)
        while outstanding > 0 do
            task.wait()
        end
    end
    -- Creating a hundred parts fires a hundred DescendantAdded events; the
    -- visuals cannot show anything useful until the batch settles, so skip the
    -- intermediate refreshes and refresh once at the end of the import.
    refreshSuppressed = true
    local total = #data.parts
    local finished = 0
    -- SetName1 takes a list of parts and one name, so a batch of new parts is
    -- grouped by name first: a hundred "Part"s become one call instead of a
    -- hundred. Unique names cost the same as before.
    local nameQueue = {}
    local nameHead = 1
    local named = 0
    local namesClosed = false
    local NAME_BATCH = 256
    local function nameWorker()
        while true do
            local first = nameHead
            local last = math.min(first + NAME_BATCH - 1, #nameQueue)
            if first > last then
                if namesClosed then
                    return
                end
                task.wait()
            else
                -- Claim this slice before the first yield so two workers never
                -- read the same parts.
                nameHead = last + 1
                local groups, order = {}, {}
                for index = first, last do
                    local item = nameQueue[index]
                    local name = tostring(item.entry.name or "Part")
                    local group = groups[name]
                    if not group then
                        group = {}
                        groups[name] = group
                        order[#order + 1] = name
                    end
                    group[#group + 1] = item.part
                end
                local jobs = {}
                for _, name in ipairs(order) do
                    jobs[#jobs + 1] = {parts = groups[name], name = name}
                end
                -- A slice with many unique names used to pay one round trip per
                -- name; send several names at the same time instead.
                modelParallelEach(jobs, NAME_WORKERS, function(job)
                    -- A failed SetName1 must still count as finished, or the
                    -- wait-for-names loop below could spin forever.
                    pcall(modelInvoke, "SetName1", job.parts, job.name)
                end)
                named = named + (last - first + 1)
            end
        end
    end
    for _ = 1, math.min(4, math.max(1, total)) do
        task.spawn(nameWorker)
    end
    local function buildEntry(entry)
        local cframe = modelDecodeCFrame(entry.cframe) + offset
        local key = skipExisting and importSpatialKey(cframe.Position) or nil
        if key and existingAt[key] then
            -- Merge mode: a part is already sitting on this spot, so leave it.
            skipped = skipped + 1
            finished = finished + 1
            if finished % 10 == 0 or finished >= total then
                progress(finished, total)
            end
            return
        end
        local part = modelInvoke("CreatePart1", entry.kind or "Normal", cframe, workspace)
        if part then
            placed[#placed + 1] = {part = part, entry = entry}
            partsOnly[#partsOnly + 1] = part
            if key then
                existingAt[key] = true
            end
            pending[#pending + 1] = {part = part, entry = entry}
            nameQueue[#nameQueue + 1] = {part = part, entry = entry}
            if #pending >= PROPERTY_BATCH then
                flushProperties()
            end
        else
            failed = failed + 1
        end
        finished = finished + 1
        if finished % 10 == 0 or finished >= total then
            progress(finished, total)
        end
    end
    -- Every CreatePart1 is a full server round trip, so a sequential loop is
    -- latency-bound no matter how fast anything else is. The workers keep that
    -- many invokes in flight; the build tool still processes them one at a
    -- time, so nothing here is re-entrant.
    local function importPartList(list)
        if #list == 0 then
            return
        end
        modelParallelEach(list, CREATE_WORKERS, function(entry)
            if type(entry) == "table" then
                if not pcall(buildEntry, entry) then
                    failed = failed + 1
                    finished = finished + 1
                end
            else
                failed = failed + 1
                finished = finished + 1
            end
        end)
    end
    -- Anchor the structural parts before any loose part exists. The flush is a
    -- hard barrier: it applies SyncBehavior1 so the anchored parts are truly
    -- fixed before the first falling part is created. Original order is kept
    -- inside each group.
    local anchoredParts, looseParts = {}, {}
    for _, entry in ipairs(data.parts) do
        if type(entry) == "table" and entry.anchored ~= false then
            anchoredParts[#anchoredParts + 1] = entry
        else
            looseParts[#looseParts + 1] = entry
        end
    end
    importPartList(anchoredParts)
    flushProperties()
    importPartList(looseParts)
    namesClosed = true
    while named < #placed do
        task.wait(0.02)
    end
    flushProperties()
    progress(total, total)
    -- Class configuration and every sub-object remote take lists, so the build
    -- is collected once and sent in chunks: the old path paid two round trips
    -- per mesh, texture, light or decoration and one per ClassId.
    local SUB_BATCH = 64
    local SYNC_BATCH = 128
    local CONFIG_BATCH = 256
    local configure = {}
    local meshCreates, meshSyncs = {}, {}
    local decorationCreates, decorationSyncs = {}, {}
    local textureCreates, textureSyncs = {}, {}
    local litParts = {}
    for _, item in ipairs(placed) do
        local part, entry = item.part, item.entry
        local classData = entry.attributes and entry.attributes.ClassId
        if type(classData) == "string" then
            local decodedIds, ids = pcall(function()
                return HttpService:JSONDecode(classData)
            end)
            if decodedIds and type(ids) == "table" then
                for _, id in ipairs(ids) do
                    if type(id) == "number" then
                        configure[#configure + 1] = {Part = part, ClassId = math.floor(id)}
                    end
                end
            end
        end
        if entry.mesh then
            local meshType = modelResolveMeshType(entry)
            meshCreates[#meshCreates + 1] = {Part = part}
            meshSyncs[#meshSyncs + 1] = {
                Part = part,
                MeshId = tostring(entry.mesh.meshId or ""),
                TextureId = tostring(entry.mesh.textureId or ""),
                MeshType = meshType,
                Scale = modelDecodeVector(entry.mesh.scale, Vector3.new(1, 1, 1)),
                Offset = modelDecodeVector(entry.mesh.offset, Vector3.new()),
                VertexColor = modelDecodeVertexColor(entry.mesh.vertexColor),
            }
        end
        for _, decoration in ipairs(entry.decorations or {}) do
            local decorationType = tostring(decoration.decorationType or "Fire")
            decorationCreates[#decorationCreates + 1] = {Part = part, DecorationType = decorationType}
            local info = {Part = part, DecorationType = decorationType}
            if decoration.color then info.Color = modelDecodeColor(decoration.color) end
            if decoration.secondaryColor then info.SecondaryColor = modelDecodeColor(decoration.secondaryColor) end
            if decoration.sparkleColor then info.SparkleColor = modelDecodeColor(decoration.sparkleColor) end
            if decoration.size then info.Size = tonumber(decoration.size) end
            if decoration.heat then info.Heat = tonumber(decoration.heat) end
            if decoration.opacity then info.Opacity = tonumber(decoration.opacity) end
            if decoration.riseVelocity then info.RiseVelocity = tonumber(decoration.riseVelocity) end
            decorationSyncs[#decorationSyncs + 1] = info
        end
        for _, texture in ipairs(entry.textures or {}) do
            local textureType = tostring(texture.textureType or "Decal")
            local face = modelEnum(Enum.NormalId, texture.face, Enum.NormalId.Front)
            textureCreates[#textureCreates + 1] = {Part = part, TextureType = textureType, Face = face}
            textureSyncs[#textureSyncs + 1] = {
                Part = part,
                TextureType = textureType,
                Face = face,
                Texture = tostring(texture.texture or ""),
                Transparency = tonumber(texture.transparency) or 0,
                StudsPerTileU = tonumber(texture.studsPerTileU),
                StudsPerTileV = tonumber(texture.studsPerTileV),
            }
        end
        if entry.lights and #entry.lights > 0 then
            litParts[#litParts + 1] = item
        end
    end
    local function chunksOf(list, size)
        local chunks = {}
        for first = 1, #list, size do
            local chunk = {}
            local last = math.min(first + size - 1, #list)
            for index = first, last do
                chunk[#chunk + 1] = list[index]
            end
            chunks[#chunks + 1] = chunk
        end
        return chunks
    end
    -- The create calls return what they made, but every sync addresses the
    -- part, so a whole chunk only needs one call in each direction.
    -- Chunks of one action touch different parts, so several of them can stay
    -- in flight together; a plain loop paid one round trip per chunk. Calls
    -- between different actions still run in the order below.
    local function sendChunked(action, descriptors, size)
        local chunks = chunksOf(descriptors, size)
        if #chunks == 0 then
            return
        end
        if #chunks == 1 then
            modelInvoke(action, chunks[1])
            return
        end
        modelParallelEach(chunks, CHUNK_WORKERS, function(chunk)
            modelInvoke(action, chunk)
        end)
    end
    -- If a handler ever answers a chunk with fewer results than it was given,
    -- the entries it skipped are created one at a time instead of vanishing.
    local function sendCreateChunks(action, descriptors, size)
        local chunks = chunksOf(descriptors, size)
        if #chunks == 0 then
            return
        end
        local function sendOne(chunk)
            local made = modelInvoke(action, chunk)
            if type(made) == "table" and #made > 0 and #made < #chunk then
                for index = #made + 1, #chunk do
                    modelInvoke(action, {chunk[index]})
                end
            end
        end
        if #chunks == 1 then
            sendOne(chunks[1])
            return
        end
        modelParallelEach(chunks, CHUNK_WORKERS, sendOne)
    end
    sendCreateChunks("CreateMeshes1", meshCreates, SUB_BATCH)
    sendCreateChunks("CreateDecorations1", decorationCreates, SUB_BATCH)
    sendCreateChunks("CreateTextures1", textureCreates, SUB_BATCH)
    sendChunked("SyncMesh1", meshSyncs, SYNC_BATCH)
    sendChunked("SyncDecorate1", decorationSyncs, SYNC_BATCH)
    sendChunked("SyncTexture1", textureSyncs, SYNC_BATCH)
    sendChunked("SyncConfigure", configure, CONFIG_BATCH)
    -- Lights stay one call per light: two lights of the same type on one part
    -- cannot be told apart by a batched SyncLighting1.
    local function finalizeLights(item)
        local part, entry = item.part, item.entry
        for _, light in ipairs(entry.lights or {}) do
            local lightType = tostring(light.lightType or "PointLight")
            local made = modelInvoke("CreateLights1", {{Part = part, LightType = lightType}})
            if made then
                local info = {
                    Part = part,
                    LightType = lightType,
                    Color = modelDecodeColor(light.color),
                    Brightness = tonumber(light.brightness),
                    Range = tonumber(light.range),
                    Shadows = light.shadows == true,
                    Angle = tonumber(light.angle),
                }
                if lightType == "SurfaceLight" and type(light.face) == "string" then
                    info.Face = modelEnum(Enum.NormalId, light.face, Enum.NormalId.Front)
                end
                modelInvoke("SyncLighting1", {info})
            end
        end
    end
    modelParallelEach(litParts, 16, finalizeLights)
    local model = modelInvoke("CreateGroup1", "Model", workspace, partsOnly)
    if model then
        modelInvoke("SetName1", {model}, "Imported " .. os.date("%H:%M:%S"))
    end
    -- Attributes and the Inserted code payload are client-side data. Apply them
    -- after the server finishes replicating the new parts, otherwise the empty
    -- server attribute set can overwrite the local writes.
    task.wait(0.25)
    for _, item in ipairs(placed) do
        local part, entry = item.part, item.entry
        for key, value in pairs(entry.attributes or {}) do
            pcall(function()
                part:SetAttribute(key, value)
            end)
        end
        if type(entry.inserted) == "string" and entry.inserted ~= "" and not part:FindFirstChild("Inserted") then
            local inserted = Instance.new("StringValue")
            inserted.Name = "Inserted"
            inserted.Value = entry.inserted
            inserted.Parent = part
        end
    end
    refreshSuppressed = false
    partsDirty = true
    NS.scheduleVisualRefresh()
    return #partsOnly, failed, model
end
-- Wrap the implementation so an unexpected throw cannot leave the visual
-- refresh suppress flag stuck on (the UI callbacks also reset it, but this
-- covers the exposed masInterpreter.importModel path).
local function importModelFile(...)
    local results = table.pack(pcall(importModelFileImpl, ...))
    if not results[1] then
        refreshSuppressed = false
        return nil, tostring(results[2])
    end
    return table.unpack(results, 2, results.n)
end
local function modelLastPath()
    if type(isfile) == "function" and type(readfile) == "function" then
        local exists = false
        pcall(function()
            exists = isfile(MODEL_FOLDER .. "/last.txt")
        end)
        if exists then
            local ok, contents = pcall(readfile, MODEL_FOLDER .. "/last.txt")
            if ok and type(contents) == "string" and contents ~= "" then
                return contents
            end
        end
    end
    return MODEL_FOLDER .. "/last.txt"
end
local modelBusy = false
local refreshModelList
local modelStatus = ModelTab:CreateLabel(IS_MAS
    and "Backs up every build part to JSON or RBXM in MAS_Models without script payloads, then rebuilds it with the game's own build remotes."
    or "Exports the parts in this place to JSON or RBXM. Set Backup name for the file; importing only exists inside Make a Server!.")
local modelNameBox, modelImportBox
local modelSelection
-- The name is not MaS-specific: export works everywhere, so the field must too.
modelNameBox = ModelTab:CreateTextbox({
    Name = "Backup name",
    Default = "build_" .. tostring(game.PlaceId),
    Placeholder = "my_build",
    MaxWidth = 200,
})
local exportButton
local exportLabel
local exportLabelColor
local function formatEta(seconds)
    if seconds ~= seconds or seconds < 1 then
        return "<1s"
    end
    if seconds < 60 then
        return string.format("%ds", math.floor(seconds + 0.5))
    end
    return string.format("%d:%02d", math.floor(seconds / 60), math.floor(seconds % 60))
end
-- VLib exposes no enable/disable on its buttons, so the underlying element is
-- locked (Active = false stops Activated) and dimmed while work runs.
local function setButtonBusy(button, label, idleColor, busy, busyText, idleText)
    if not (button and button.Instance) then
        return
    end
    local element = button.Instance
    element.Active = not busy
    element.BackgroundTransparency = busy and 0.55 or 0
    if label then
        label.Text = busy and busyText or idleText
        label.TextColor3 = busy and Color3.fromRGB(128, 138, 150) or idleColor
    end
end
local function runModelExport(button, label, idleColor, kind)
    if modelBusy then
        return
    end
    local rbxm = kind == "rbxm"
    local idleText = rbxm and "Export workspace RBXM" or "Export workspace JSON"
    local exporter = rbxm and exportWorkspaceModelRbxm or exportWorkspaceModel
    modelBusy = true
    setButtonBusy(button, label, idleColor, true, "Exporting...", idleText)
    modelStatus:Set(rbxm and "Packing workspace into RBXM..." or "Exporting workspace build...")
    local exportStartedAt = os.clock()
    task.spawn(function()
        local name = modelNameBox and modelNameBox:Get() or ("build_" .. tostring(game.PlaceId))
        local finished, count, bytes, path, skipped = pcall(exporter, name, function(index, total)
            if index < total and index % 25 ~= 0 then
                return
            end
            local elapsed = math.max(os.clock() - exportStartedAt, 0.001)
            if index >= total then
                modelStatus:Set(string.format("Exported %d parts - writing %s...", index, rbxm and "RBXM" or "JSON"))
                return
            end
            local rate = index / elapsed
            local eta = rate > 0 and (total - index) / rate or 0
            modelStatus:Set(string.format("Exporting %d / %d (%d%%) - %d parts/s - ETA %s",
                index, total, math.floor(index / total * 100), math.floor(rate + 0.5), formatEta(eta)))
        end)
        if not finished then
            count, bytes = nil, count
        end
        local elapsed = math.max(os.clock() - exportStartedAt, 0.001)
        if count then
            local folder = modelWorkspaceFolder()
            local shown = path
            if folder then
                shown = folder .. "\\" .. path:gsub("/", "\\")
            else
                shown = path .. " (in your executor's Workspace folder)"
            end
            local message = string.format("Exported %d parts (%.1f KB) as %s in %.1fs to %s",
                count, bytes / 1024, rbxm and "RBXM" or "JSON", elapsed, shown)
            if skipped > 0 then
                message = message .. string.format(" (%d skipped)", skipped)
            end
            modelStatus:Set(message)
            if refreshModelList then
                refreshModelList()
            end
            if modelImportBox then
                modelImportBox:Set(path)
            end
        else
            modelStatus:Set("Export failed: " .. tostring(bytes))
        end
        modelBusy = false
        setButtonBusy(button, label, idleColor, false, "Exporting...", idleText)
    end)
end
exportButton = ModelTab:CreateButton({
    Name = "Export workspace JSON",
    Callback = function() runModelExport(exportButton, exportLabel, exportLabelColor, "json") end,
})
exportLabel = exportButton.Instance and exportButton.Instance:FindFirstChildOfClass("TextLabel")
if exportLabel then
    exportLabelColor = exportLabel.TextColor3
end
local exportRbxmButton, exportRbxmLabel, exportRbxmColor
exportRbxmButton = ModelTab:CreateButton({
    Name = "Export workspace RBXM",
    Callback = function() runModelExport(exportRbxmButton, exportRbxmLabel, exportRbxmColor, "rbxm") end,
})
exportRbxmLabel = exportRbxmButton.Instance and exportRbxmButton.Instance:FindFirstChildOfClass("TextLabel")
exportRbxmColor = exportRbxmLabel and exportRbxmLabel.TextColor3 or nil
ModelTab:CreateButton({
    Name = "Copy backup folder path",
    Callback = function()
        local folder = modelWorkspaceFolder()
        local text = folder and (folder .. "\\" .. MODEL_FOLDER) or MODEL_FOLDER
        if type(setclipboard) == "function" then
            pcall(setclipboard, text)
            modelStatus:Set("Copied: " .. text)
        end
    end,
})
if IS_MAS then
modelImportBox = ModelTab:CreateTextbox({
    Name = "Import file",
    Default = modelLastPath(),
    Placeholder = "MAS_Models/build.json or .rbxm",
    MaxWidth = 240,
    Callback = function()
        -- Typing a path takes priority over an old dropdown selection.
        modelSelection = nil
    end,
})
ModelTab:CreateLabel("Logic graph")
local graphExportLabel
local graphExportLabelColor
local graphExportBusy = false
local function runGraphExport(button, label, idleColor)
    if graphExportBusy then
        return
    end
    if type(NS.exportGraphJson) ~= "function" then
        modelStatus:Set("No logic graph open yet - open the logic graph before exporting.")
        return
    end
    graphExportBusy = true
    setButtonBusy(button, label, idleColor, true, "Exporting graph...", "Export logic graph")
    modelStatus:Set("Building logic graph snapshot...")
    task.spawn(function()
        local exported, json = pcall(NS.exportGraphJson)
        if not exported then
            json = nil
        end
        if type(json) ~= "string" or json == "" then
            graphExportBusy = false
            setButtonBusy(button, label, idleColor, false, "Exporting graph...", "Export logic graph")
            modelStatus:Set("Logic graph export failed: could not encode the snapshot.")
            return
        end
        if type(makefolder) == "function" then
            pcall(makefolder, MODEL_FOLDER)
        end
        local path = MODEL_FOLDER .. "/LogicGraph.json"
        local ok, err = pcall(writefile, path, json)
        graphExportBusy = false
        setButtonBusy(button, label, idleColor, false, "Exporting graph...", "Export logic graph")
        if ok then
            modelStatus:Set("Logic graph saved to " .. path)
            if refreshModelList then
                refreshModelList()
            end
        else
            modelStatus:Set("Logic graph save failed: " .. tostring(err))
        end
    end)
end
graphExportButton = ModelTab:CreateButton({
    Name = "Export logic graph",
    Callback = function() runGraphExport(graphExportButton, graphExportLabel, graphExportLabelColor) end,
})
graphExportLabel = graphExportButton.Instance and graphExportButton.Instance:FindFirstChildOfClass("TextLabel")
if graphExportLabel then
    graphExportLabelColor = graphExportLabel.TextColor3
end
ModelTab:CreateButton({
    Name = "Import logic graph",
    Callback = function()
        if type(NS.openGraphImport) ~= "function" and type(NS.openLogicGraph) == "function" then
            NS.openLogicGraph()
        end
        if type(NS.openGraphImport) == "function" then
            NS.openGraphImport()
        end
    end,
})
end
local modelOffsetBox = ModelTab:CreateTextbox({
    Name = "Offset X,Y,Z",
    Default = "0,0,0",
    Placeholder = "0,0,0",
    MaxWidth = 120,
})
-- Every backup written by this tab lands in MODEL_FOLDER, so the dropdown can
-- just list that folder instead of making you retype a filename.
local modelDropdown
local modelFileDropdown
local modelFilterBox
local modelOptionPaths = {}
local function modelNormalizePath(path)
    return (tostring(path):gsub("\\", "/"))
end
local function modelScanJoin(root, item)
    local path = modelNormalizePath(item)
    if path == "." or path == ".." or path == "" then
        return nil
    end
    if path:find("/", 1, true) then
        return path
    end
    return modelNormalizePath(root):gsub("/+$", "") .. "/" .. path
end
local function modelRelativeScanPath(root, path)
    local rootPath = modelNormalizePath(root):gsub("/+$", "")
    local prefix = rootPath .. "/"
    if path:sub(1, #prefix) == prefix then
        return path:sub(#prefix + 1)
    end
    -- listfiles may return an absolute path while MODEL_FOLDER is relative.
    local marker = "/" .. rootPath .. "/"
    local at = path:find(marker, 1, true)
    if at then
        return path:sub(at + #marker)
    end
    return path
end
local function collectSavedModels(filter)
    local names = {}
    modelOptionPaths = {}
    if type(listfiles) ~= "function" then
        return names
    end
    local root = MODEL_FOLDER
    local limit = 400
    local seen = {}
    local needle = type(filter) == "string"
        and filter:lower():gsub("^%s+", ""):gsub("%s+$", "") or ""
    local function walk(folder, depth)
        if depth > 3 or #names >= limit then
            return
        end
        local ok, items = pcall(listfiles, folder)
        if not ok or type(items) ~= "table" then
            return
        end
        for _, item in ipairs(items) do
            if #names >= limit then
                return
            end
            local path = modelScanJoin(folder, item)
            if path then
                local lower = path:lower()
                if lower:match("%.json$") or lower:match("%.rbxm$") then
                    local key = lower
                    if not seen[key] then
                        seen[key] = true
                        local rel = modelRelativeScanPath(root, path)
                        if needle == "" or rel:lower():find(needle, 1, true) then
                            modelOptionPaths[rel] = path
                            names[#names + 1] = rel
                        end
                    end
                elseif depth < 3 and type(isfolder) == "function" then
                    local folderOk, isDir = pcall(isfolder, path)
                    if folderOk and isDir then
                        walk(path, depth + 1)
                    end
                end
            end
        end
    end
    walk(root, 0)
    table.sort(names)
    return names
end
refreshModelList = function()
    local filter = modelFilterBox and modelFilterBox:Get() or ""
    local names = collectSavedModels(filter)
    local count = #names
    local filtered = filter:gsub("^%s+", ""):gsub("%s+$", "") ~= ""
    if modelDropdown then
        -- VLib renders an empty option list as a 44px blank panel, so give it
        -- one inert row to make the empty state obvious.
        modelDropdown:Refresh(count > 0 and names or { filtered and "No matching models" or "No saved models yet" })
    end
    if modelFileDropdown then
        modelFileDropdown:Refresh(count > 0 and names or { filtered and "No matching files" or "No model files found" })
    end
    return count
end
local queueSelection = {}
modelDropdown = ModelTab:CreateDropdown({
    Name = "Saved models",
    Options = {},
    Multi = true,
    Callback = function(selection)
        queueSelection = type(selection) == "table" and selection or {}
        if #queueSelection == 1 then
            local path = modelOptionPaths[queueSelection[1]]
            if path then
                modelSelection = queueSelection[1]
                modelImportBox:Set(path)
            end
        end
        if #queueSelection == 0 then
            modelStatus:Set("No model selected.")
        else
            modelStatus:Set(string.format("%d model(s) selected - press Import selected, or one model then Import model", #queueSelection))
        end
    end,
})
modelFileDropdown = ModelTab:CreateDropdown({
    Name = "Pick import file",
    Options = {},
    Callback = function(choice)
        if type(choice) ~= "string" then
            return
        end
        local path = modelOptionPaths[choice]
        if not path then
            modelStatus:Set("No model file selected.")
            return
        end
        modelSelection = choice
        modelImportBox:Set(path)
        modelStatus:Set("Selected " .. choice .. " - press Import model")
    end,
})
modelFilterBox = ModelTab:CreateTextbox({
    Name = "Filter models",
    Placeholder = "name or folder",
    MaxWidth = 180,
    Callback = function()
        local count = refreshModelList()
        modelStatus:Set(count > 0 and string.format("%d model file(s) match", count) or "No model files match that filter.")
    end,
})
local mergeEnabled = false
ModelTab:CreateButton({
    Name = "Import selected models",
    Callback = function()
        if modelBusy then
            return
        end
        local paths = {}
        for _, name in ipairs(queueSelection) do
            local path = modelOptionPaths[name]
            if path then
                paths[#paths + 1] = path
            end
        end
        if #paths == 0 then
            modelStatus:Set("Tick one or more models in the Saved models dropdown first.")
            return
        end
        local buildTool, toolError = modelEnsureBuildTool(3)
        if not buildTool then
            modelStatus:Set("Import refused: " .. tostring(toolError))
            return
        end
        modelBusy = true
        task.spawn(function()
            local totalCreated = 0
            for index, path in ipairs(paths) do
                local started = os.clock()
                local ok, created, failed, model, skipped = pcall(importModelFile, path, modelParseOffset(modelOffsetBox:Get()), function(partIndex, total)
                    if partIndex % 25 == 0 or partIndex >= total then
                        modelStatus:Set(string.format("Queue %d/%d - %d / %d parts", index, #paths, partIndex, total))
                    end
                end, {skipExisting = mergeEnabled})
                if not (ok and type(created) == "number") then
                    -- importModelFile suppresses auto refresh while it batches;
                    -- if it threw, that flag would otherwise stay on forever.
                    refreshSuppressed = false
                    -- A thrown error arrives as created; a normal refusal returns
                    -- nil plus the message in failed.
                    local reason = (not ok and created) or failed or created
                    modelStatus:Set(string.format("Queue stopped at %d/%d: %s", index, #paths, tostring(reason)))
                    modelBusy = false
                    return
                end
                totalCreated = totalCreated + created
                modelStatus:Set(string.format("Queue %d/%d done: %d parts in %.1fs", index, #paths, created, os.clock() - started))
            end
            modelBusy = false
            refreshModelList()
            modelStatus:Set(string.format("Queue finished: %d parts from %d model(s)", totalCreated, #paths))
        end)
    end,
})
ModelTab:CreateButton({
    Name = "Refresh model list",
    Callback = function()
        local filter = modelFilterBox and modelFilterBox:Get() or ""
        filter = filter:gsub("^%s+", ""):gsub("%s+$", "")
        local count = refreshModelList()
        if count > 0 then
            if filter ~= "" then
                modelStatus:Set(string.format("%d model file(s) match %q", count, filter))
            else
                modelStatus:Set(string.format("%d saved model(s) in %s and its subfolders", count, MODEL_FOLDER))
            end
        elseif filter ~= "" then
            modelStatus:Set("No model files match that filter.")
        else
            modelStatus:Set("No saved models yet - export one first (" .. MODEL_FOLDER .. ")")
        end
    end,
})
refreshModelList()
local modelRenameBox = ModelTab:CreateTextbox({
    Name = "New name",
    Placeholder = "my_build",
    MaxWidth = 200,
})
local pendingDeleteAt = 0
local pendingDeletePath = nil
local function selectedModel()
    local typed = modelImportBox and modelImportBox:Get() or ""
    typed = typed:gsub("^%s+", ""):gsub("%s+$", "")
    if modelSelection and modelOptionPaths[modelSelection] then
        local selectedPath = modelOptionPaths[modelSelection]
        -- A path typed after picking from the dropdown wins over the stale
        -- selection; otherwise an empty box means "use the picked file".
        if typed == "" or modelNormalizePath(typed):lower() == modelNormalizePath(selectedPath):lower() then
            return selectedPath, modelSelection
        end
    end
    if typed == "" then
        return nil
    end
    if not typed:find("[/\\]") then
        typed = MODEL_FOLDER .. "/" .. typed
    end
    if not typed:lower():match("%.json$") and not typed:lower():match("%.rbxm$") then
        -- Typed short names keep the old JSON default; saved entries always
        -- carry an explicit extension.
        typed = typed .. ".json"
    end
    return typed, typed:match("([^/\\]+)$") or typed
end
local function modelFileExists(path)
    if type(isfile) ~= "function" then
        return false
    end
    local ok, exists = pcall(isfile, path)
    return ok and exists == true
end
local function modelRemoveFile(path)
    if type(delfile) == "function" then
        local ok = pcall(delfile, path)
        if ok then
            return true
        end
    end
    return false
end
ModelTab:CreateButton({
    Name = "Model info",
    Callback = function()
        local path, name = selectedModel()
        if not path then
            modelStatus:Set("Pick a saved model first.")
            return
        end
        local text, readError = modelReadText(path)
        if not text then
            modelStatus:Set("Info failed: " .. tostring(readError))
            return
        end
        local data, dataError = modelDataFromContents(path, text)
        if not data then
            modelStatus:Set("Info: " .. tostring(dataError))
            return
        end
        local kinds = {}
        for _, entry in ipairs(data.parts) do
            local key = tostring(entry.kind or "part")
            kinds[key] = (kinds[key] or 0) + 1
        end
        local bits = {}
        for key, count in pairs(kinds) do
            bits[#bits + 1] = count .. " " .. key
        end
        table.sort(bits)
        modelStatus:Set(string.format("%s: %d parts (%.1f KB) - %s", name, #data.parts, #text / 1024, table.concat(bits, ", ")))
    end,
})
ModelTab:CreateButton({
    Name = "Copy selected path",
    Callback = function()
        local path = selectedModel()
        if not path then
            modelStatus:Set("Pick a saved model first.")
            return
        end
        if type(setclipboard) ~= "function" then
            modelStatus:Set("Clipboard unavailable in this executor.")
            return
        end
        if pcall(setclipboard, path) then
            modelStatus:Set("Copied path: " .. path)
        else
            modelStatus:Set("Could not copy the model path.")
        end
    end,
})
ModelTab:CreateButton({
    Name = "Rename selected",
    Callback = function()
        local path, name = selectedModel()
        if not path then
            modelStatus:Set("Pick a saved model first.")
            return
        end
        local newName = modelRenameBox and modelRenameBox:Get() or ""
        newName = newName:gsub("^%s+", ""):gsub("%s+$", ""):gsub("[^%w_%- ]", "")
        if newName == "" then
            modelStatus:Set("Type a new name first.")
            return
        end
        local extension = path:lower():match("%.([%w]+)$") or "json"
        if extension ~= "json" and extension ~= "rbxm" then extension = "json" end
        local folder = path:match("^(.*)[/\\][^/\\]+$") or MODEL_FOLDER
        folder = modelNormalizePath(folder)
        local target = folder .. "/" .. newName .. "." .. extension
        if modelNormalizePath(target):lower() == modelNormalizePath(path):lower() then
            modelStatus:Set("That is already the file name.")
            return
        end
        if modelFileExists(target) then
            modelStatus:Set("A model named " .. newName .. " already exists.")
            return
        end
        local renamed = false
        if type(renamefile) == "function" then
            local ok = pcall(renamefile, path, target)
            renamed = ok and modelFileExists(target)
        end
        if not renamed then
            local text = modelReadText(path)
            if not text then
                modelStatus:Set("Rename failed: could not read " .. name .. ".")
                return
            end
            local wrote = pcall(writefile, target, text)
            if not wrote or not modelRemoveFile(path) then
                modelStatus:Set("Rename failed: copy to " .. newName .. " did not complete.")
                return
            end
        end
        modelImportBox:Set(target)
        modelSelection = nil
        refreshModelList()
        modelStatus:Set("Renamed " .. name .. " -> " .. newName)
    end,
})
ModelTab:CreateButton({
    Name = "Duplicate selected",
    Callback = function()
        local path, name = selectedModel()
        if not path then
            modelStatus:Set("Pick a saved model first.")
            return
        end
        local text = modelReadText(path)
        if not text then
            modelStatus:Set("Duplicate failed: could not read " .. name .. ".")
            return
        end
        local extension = path:lower():match("%.([%w]+)$") or "json"
        if extension ~= "json" and extension ~= "rbxm" then extension = "json" end
        local folder = path:match("^(.*)[/\\][^/\\]+$") or MODEL_FOLDER
        folder = modelNormalizePath(folder)
        local baseFile = path:match("([^/\\]+)$") or name
        local baseName = baseFile:gsub("%.[%w]+$", "")
        local copyName = baseName .. "_copy"
        local index = 2
        while modelFileExists(folder .. "/" .. copyName .. "." .. extension)
            or modelFileExists(folder .. "/" .. copyName .. ".json")
            or modelFileExists(folder .. "/" .. copyName .. ".rbxm") do
            copyName = baseName .. "_copy" .. index
            index = index + 1
        end
        local target = folder .. "/" .. copyName .. "." .. extension
        if not pcall(writefile, target, text) then
            modelStatus:Set("Duplicate failed: could not write " .. copyName .. ".")
            return
        end
        modelImportBox:Set(target)
        refreshModelList()
        modelStatus:Set("Duplicated " .. name .. " -> " .. copyName)
    end,
})
ModelTab:CreateButton({
    Name = "Delete selected",
    Callback = function()
        local path, name = selectedModel()
        if not path then
            modelStatus:Set("Pick a saved model first.")
            return
        end
        if path ~= pendingDeletePath or os.clock() - pendingDeleteAt > 5 then
            -- Two clicks on the same file within five seconds: a single
            -- misclick never deletes, and changing the selection re-arms.
            pendingDeleteAt = os.clock()
            pendingDeletePath = path
            modelStatus:Set("Click Delete selected again within 5s to remove " .. name)
            return
        end
        pendingDeleteAt = 0
        pendingDeletePath = nil
        if modelRemoveFile(path) then
            modelSelection = nil
            refreshModelList()
            modelStatus:Set("Deleted " .. name)
        else
            modelStatus:Set("Delete failed: delfile unavailable.")
        end
    end,
})
ModelTab:CreateButton({
    Name = "Copy build to clipboard",
    Callback = function()
        if modelBusy then
            return
        end
        if type(setclipboard) ~= "function" then
            modelStatus:Set("Clipboard unavailable in this executor.")
            return
        end
        modelBusy = true
        modelStatus:Set("Encoding build for the clipboard...")
        task.spawn(function()
            local tempName = "clipboard_build"
            local count, bytes, path = exportWorkspaceModel(tempName)
            if not count then
                modelBusy = false
                modelStatus:Set("Clipboard export failed: " .. tostring(bytes))
                return
            end
            local text = modelReadText(path)
            if text and pcall(setclipboard, text) then
                modelStatus:Set(string.format("%d parts (%.1f KB) copied to clipboard", count, bytes / 1024))
            else
                modelStatus:Set("Clipboard export failed: could not copy the file.")
            end
            modelRemoveFile(path)
            modelBusy = false
        end)
    end,
})
ModelTab:CreateButton({
    Name = "Import from clipboard",
    Callback = function()
        if modelBusy then
            return
        end
        if type(getclipboard) ~= "function" then
            modelStatus:Set("Clipboard unavailable in this executor.")
            return
        end
        local text = getclipboard()
        if type(text) ~= "string" or text == "" then
            modelStatus:Set("Clipboard is empty.")
            return
        end
        local data, dataError = modelDataFromContents("clipboard", text)
        if not data then
            modelStatus:Set("Clipboard is not a model: " .. tostring(dataError))
            return
        end
        local extension = data.sourceFormat == "rbxm" and "rbxm" or "json"
        local target = MODEL_FOLDER .. "/clipboard_import." .. extension
        if not pcall(writefile, target, text) then
            modelStatus:Set("Could not write " .. target)
            return
        end
        modelImportBox:Set(target)
        modelStatus:Set(string.format("Clipboard model (%d parts) saved - press Import model", #data.parts))
        refreshModelList()
    end,
})
ModelTab:CreateToggle({
    Name = "Merge (skip parts already there)",
    Default = false,
    Callback = function(enabled)
        mergeEnabled = enabled
    end,
})
ModelTab:CreateButton({
    Name = "Show model folder",
    Callback = function()
        -- The Import dropdown shows "No model files found" when listfiles sees
        -- nothing, and that usually means the executor is reading a different
        -- folder from the one the exports go to. Spell out the folder that was
        -- scanned and what is in it, so a mismatch is obvious instead of silent.
        local lines = {}
        lines[1] = "Scanned folder: " .. MODEL_FOLDER
        if type(getworkspacefolder) == "function" then
            local ok, resolved = pcall(getworkspacefolder)
            if ok and type(resolved) == "string" then
                lines[2] = "Executor workspace: " .. resolved
            else
                lines[2] = "Executor workspace: getworkspacefolder failed (" .. tostring(resolved) .. ")"
            end
        else
            lines[2] = "Executor workspace: unavailable (no getworkspacefolder)"
        end
        local folderOk, folderIsDir = false, false
        if type(isfolder) == "function" then
            folderOk, folderIsDir = pcall(isfolder, MODEL_FOLDER)
        end
        lines[3] = string.format("isfolder says: %s", tostring(folderOk and folderIsDir or false))
        local listed, items = pcall(listfiles, MODEL_FOLDER)
        if not listed then
            lines[4] = "listfiles error: " .. tostring(items)
        elseif type(items) ~= "table" then
            lines[4] = "listfiles returned " .. type(items)
        elseif #items == 0 then
            lines[4] = "listfiles: folder is empty (or not readable)"
        else
            local shown = {}
            for index = 1, math.min(#items, 6) do
                shown[#shown + 1] = tostring(items[index])
            end
            lines[4] = string.format("listfiles: %d entries - %s", #items, table.concat(shown, ", "))
        end
        modelStatus:Set(table.concat(lines, "\n"))
        refreshModelList()
    end,
})
local modelUrlBox = ModelTab:CreateTextbox({
    Name = "Model URL",
    Placeholder = "https://example.com/model.rbxm",
    MaxWidth = 240,
})
ModelTab:CreateButton({
    Name = "Download model from URL",
    Callback = function()
        if modelBusy then
            return
        end
        local url = (modelUrlBox:Get() or ""):gsub("^%s+", ""):gsub("%s+$", "")
        if not url:match("^https?://") then
            modelStatus:Set("Enter an http(s) URL first.")
            return
        end
        modelBusy = true
        modelStatus:Set("Downloading model...")
        task.spawn(function()
            local ok, body = pcall(HttpService.GetAsync, HttpService, url, true)
            if not ok or type(body) ~= "string" then
                modelBusy = false
                modelStatus:Set("Download failed: " .. tostring(body))
                return
            end
            local data, dataError = modelDataFromContents(url, body)
            if not data then
                modelBusy = false
                modelStatus:Set("URL did not return a valid model: " .. tostring(dataError))
                return
            end
            local extension = data.sourceFormat == "rbxm" and "rbxm" or "json"
            local target = MODEL_FOLDER .. "/url_import." .. extension
            local wrote, writeError = pcall(writefile, target, body)
            if not wrote then
                modelBusy = false
                modelStatus:Set("Download saved in memory, write failed: " .. tostring(writeError))
                return
            end
            modelImportBox:Set(target)
            refreshModelList()
            modelBusy = false
            modelStatus:Set(string.format("Downloaded %d parts as %s - press Import model", #data.parts, extension:upper()))
        end)
    end,
})
-- Snapshots reuse the export encoder, so an autosave is byte-identical to a
-- manual export and can be restored straight from the dropdown.
local autosaveEnabled = false
local function pruneAutosaves(keep)
    if type(listfiles) ~= "function" then
        return
    end
    local ok, files = pcall(listfiles, MODEL_FOLDER)
    if not ok or type(files) ~= "table" then
        return
    end
    local snapshots = {}
    for _, file in ipairs(files) do
        local name = tostring(file):match("([^/\\]+)%.json$")
        if name and name:match("^auto_%d+_%d+$") then
            snapshots[#snapshots + 1] = name
        end
    end
    table.sort(snapshots)
    for index = 1, #snapshots - keep do
        modelRemoveFile(MODEL_FOLDER .. "/" .. snapshots[index] .. ".json")
    end
end
local function writeSnapshot()
    if modelBusy then
        return
    end
    modelBusy = true
    local count = exportWorkspaceModel("auto_" .. os.date("%Y%m%d_%H%M%S"))
    modelBusy = false
    if count then
        pruneAutosaves(8)
        modelStatus:Set("Autosaved " .. count .. " parts")
        refreshModelList()
    end
end
ModelTab:CreateButton({
    Name = "Snapshot build now",
    Callback = function()
        task.spawn(writeSnapshot)
    end,
})
ModelTab:CreateToggle({
    Name = "Auto snapshot every 5 min",
    Default = false,
    Callback = function(enabled)
        autosaveEnabled = enabled
        if not enabled then
            return
        end
        task.spawn(function()
            while autosaveEnabled and not unloaded do
                task.wait(300)
                if autosaveEnabled and not unloaded then
                    writeSnapshot()
                end
            end
        end)
    end,
})
local importButton
local importLabel
local importLabelColor
importButton = ModelTab:CreateButton({
    Name = "Import model",
    Callback = function()
        if modelBusy then
            return
        end
        local buildTool, toolError = modelEnsureBuildTool(3)
        if not buildTool then
            modelStatus:Set("Import refused: " .. tostring(toolError))
            return
        end
        local path = selectedModel()
        if not path then
            modelStatus:Set("Pick a saved model or enter a file path first.")
            return
        end
        modelBusy = true
        setButtonBusy(importButton, importLabel, importLabelColor, true, "Importing...", "Import model")
        modelStatus:Set("Reading " .. path)
        local importStartedAt = os.clock()
        task.spawn(function()
            local ok, created, failed, model, skipped = pcall(importModelFile, path, modelParseOffset(modelOffsetBox:Get()), function(index, total)
                if index < total and index % 10 ~= 0 then
                    return
                end
                local elapsed = math.max(os.clock() - importStartedAt, 0.001)
                local rate = index / elapsed
                local eta = rate > 0 and math.max(total - index, 0) / rate or 0
                if index >= total then
                    modelStatus:Set(string.format("Imported %d / %d (100%%) in %.1fs - %d parts/s - finalizing...",
                        index, total, elapsed, math.floor(rate + 0.5)))
                else
                    local percent = total > 0 and math.floor(index / total * 100) or 100
                    modelStatus:Set(string.format("Importing %d / %d (%d%%) - %d parts/s - ETA %s",
                        index, total, percent, math.floor(rate + 0.5), formatEta(eta)))
                end
            end, {skipExisting = mergeEnabled})
            local elapsed = math.max(os.clock() - importStartedAt, 0.001)
            if ok and type(created) == "number" then
                local summary = string.format("Imported %d parts in %.1fs (%d parts/s, %d failed) into %s",
                    created, elapsed, math.floor(created / elapsed + 0.5), failed or 0, model and model.Name or "a model")
                if (skipped or 0) > 0 then
                    summary = summary .. string.format(" - %d skipped (already there)", skipped)
                end
                modelStatus:Set(summary)
            else
                refreshSuppressed = false
                local reason = (not ok and created) or failed or created
                modelStatus:Set("Import failed: " .. tostring(reason))
            end
            modelBusy = false
            setButtonBusy(importButton, importLabel, importLabelColor, false, "Importing...", "Import model")
        end)
    end,
})
importLabel = importButton.Instance and importButton.Instance:FindFirstChildOfClass("TextLabel")
if importLabel then
    importLabelColor = importLabel.TextColor3
end
end
if type(masInterpreter) == "table" then
    masInterpreter.exportModel = exportWorkspaceModel
    masInterpreter.exportModelRbxm = exportWorkspaceModelRbxm
    if IS_MAS then
        masInterpreter.importModel = importModelFile
    end
        masInterpreter.openGraph = NS.openLogicGraph
    masInterpreter.refreshGraph = refreshLogicGraph
end
NS.setupModelTab()
-- ==========================================================================
-- External script loaders. These run third-party code with the executor's full
-- permissions, so nothing loads until the user presses the button. The URL can
-- be replaced with any direct HTTPS source, and presets keep the common tools
-- one click away.
-- ==========================================================================
function NS.setupScriptsTab()
    if not ScriptsTab then
        return
    end
    local presets = {
        {
            name = "Infinite Yield",
            url = "https://raw.githubusercontent.com/EdgeIY/infiniteyield/master/source",
            wrap = true,
            note = "Admin command line (450+ commands). Loads with loadstring(game:HttpGet(...)).",
        },
        {
            name = "Dark Dex",
            url = "https://raw.githubusercontent.com/Babyhamsta/RBLX_Scripts/main/Universal/BypassedDarkDexV3.lua",
            wrap = true,
            note = "Bypassed Dark Dex V3 instance explorer; needs cloneref/getgenv support.",
        },
        {
            name = "Dex++",
            url = "https://github.com/AZYsGithub/DexPlusPlus/releases/latest/download/out.lua",
            wrap = true,
            note = "Dex++ explorer by AZY: mobile support, saveinstance, and decompiler fallbacks.",
        },
        {
            name = "Cobalt Spy",
            url = "https://raw.githubusercontent.com/Wortexios/CobaltSpy/refs/heads/main/Cobalt",
            note = "Remote spy. Uses a raw mirror that works better with HttpGet; the author notes it may not run on Xeno/Solara.",
        },
        {
            name = "Hydroxide",
            code = [=[local function webImport(file)
    local ok, chunk = pcall(function()
        return loadstring(game:HttpGetAsync("https://raw.githubusercontent.com/Upbolt/Hydroxide/revision/" .. file .. ".lua"), file .. ".lua")
    end)
    if not ok or type(chunk) ~= "function" then
        warn("Hydroxide: could not load " .. tostring(file) .. ": " .. tostring(chunk))
        return
    end
    local ran, err = pcall(chunk)
    if not ran then
        warn("Hydroxide error: " .. tostring(err))
    end
end
webImport("init")
webImport("ui/main")]=],
            note = "Remote spy. Uses Hydroxide's official multi-file loader.",
        },
        {
            name = "SimpleSpy",
            url = "https://raw.githubusercontent.com/exxtremestuffs/SimpleSpySource/master/SimpleSpy.lua",
            note = "Remote spy with a small event log UI.",
        },
        {
            name = "Auto Prompt (VLib)",
            code = [==[
-- Auto Prompt: fires nearby ProximityPrompts. Window is built with VLib.
local VLIB_URL = "https://raw.githubusercontent.com/IcantAffordSynapse/vaehzlib/refs/heads/main/src.lua"
local loaded, VLib = pcall(function()
    return loadstring(game:HttpGet(VLIB_URL))()
end)
if not loaded then
    warn("Auto Prompt: could not load VLib: " .. tostring(VLib))
    return
end
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local GuiService = game:GetService("GuiService")
local player = Players.LocalPlayer
pcall(function()
    GuiService:SetGameplayPausedNotificationEnabled(false)
end)
local Window = VLib:CreateWindow({
    Title = "Auto Prompt",
    Accent = Color3.fromRGB(94, 115, 255),
})
local Tab = Window:CreateTab({ Name = "Autofarm", Icon = "target" })
local config = {
    autoFire = false,
    autoHold = false,
    fireDelay = 0.1,
    holdDelay = 1,
    range = 10,
}
local fireToken = 0
local holdToken = 0
local function rootPart()
    local character = player.Character
    return character and character:FindFirstChild("HumanoidRootPart")
end
local function promptPosition(prompt)
    local parent = prompt.Parent
    if parent and parent:IsA("BasePart") then
        return parent.Position
    elseif parent and parent:IsA("Attachment") then
        return parent.WorldPosition
    end
    return nil
end
local function firePrompt(prompt)
    prompt:InputHoldBegin()
    task.wait(prompt.HoldDuration)
    prompt:InputHoldEnd()
end
local function fireNearby()
    local hrp = rootPart()
    if not hrp then
        return
    end
    for _, prompt in ipairs(Workspace:GetDescendants()) do
        if prompt:IsA("ProximityPrompt") then
            local position = promptPosition(prompt)
            if position and (hrp.Position - position).Magnitude <= config.range then
                task.spawn(firePrompt, prompt)
            end
        end
    end
end
local function instantPrompts()
    for _, prompt in ipairs(Workspace:GetDescendants()) do
        if prompt:IsA("ProximityPrompt") then
            prompt.HoldDuration = 0
        end
    end
end
local function startFireLoop()
    fireToken = fireToken + 1
    local token = fireToken
    task.spawn(function()
        while config.autoFire and fireToken == token do
            fireNearby()
            task.wait(config.fireDelay)
        end
    end)
end
local function startHoldLoop()
    holdToken = holdToken + 1
    local token = holdToken
    task.spawn(function()
        while config.autoHold and holdToken == token do
            instantPrompts()
            task.wait(config.holdDelay)
        end
    end)
end
Tab:CreateToggle({
    Name = "Auto ProximityPrompt",
    Default = false,
    Callback = function(value)
        config.autoFire = value
        if value then
            startFireLoop()
        else
            fireToken = fireToken + 1
        end
    end,
})
Tab:CreateSlider({
    Name = "Auto-fire delay (ms)",
    Min = 0,
    Max = 1000,
    Increment = 10,
    Default = 100,
    Callback = function(value)
        config.fireDelay = value / 1000
    end,
})
Tab:CreateToggle({
    Name = "Auto instant hold",
    Default = false,
    Callback = function(value)
        config.autoHold = value
        if value then
            startHoldLoop()
        else
            holdToken = holdToken + 1
        end
    end,
})
Tab:CreateButton({ Name = "Instant hold once", Callback = instantPrompts })
Tab:CreateSlider({
    Name = "Instant hold delay (ms)",
    Min = 0,
    Max = 10000,
    Increment = 100,
    Default = 1000,
    Callback = function(value)
        config.holdDelay = value / 1000
    end,
})
Tab:CreateSlider({
    Name = "Distance threshold (studs)",
    Min = 0,
    Max = 100,
    Increment = 1,
    Default = 10,
    Callback = function(value)
        config.range = value
    end,
})
]==],
            note = "Fires ProximityPrompts close to your character, with a VLib autofarm window: auto-fire, instant hold, once-only hold, and delay/range sliders. Ported from the CalmLib version to VLib.",
        },
        {
            name = "Custom URL",
            url = "",
            note = "Paste a direct HTTPS URL to a Lua source, then press Load script.",
        },
    }
    local byName = {}
    local options = {}
    for _, preset in ipairs(presets) do
        byName[preset.name] = preset
        options[#options + 1] = preset.name
    end
    local selected = presets[1]
    local busy = false
    local urlBox
    local noteLabel
    local statusLabel
    local function setStatus(text)
        if statusLabel and not unloaded then
            statusLabel:Set(text)
        end
    end
    local function trim(text)
        return tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", "")
    end
    local function choose(preset)
        if not preset then
            return
        end
        selected = preset
        if urlBox then
            urlBox:Set(preset.url or "")
        end
        if noteLabel then
            noteLabel:Set(preset.note or "")
        end
        setStatus(preset.name .. " selected.")
    end
    local canLoad = type(loadstring) == "function"
    local http = NS.httpGetFunction()
    local canFetch = http ~= nil
    ScriptsTab:CreateLabel("External loaders")
    ScriptsTab:CreateLabel("Only run scripts from sources you trust. They execute with the executor's full permissions and can change the place, your character, or the UI.")
    ScriptsTab:CreateLabel(string.format("Capabilities: loadstring %s  -  HttpGet %s", canLoad and "available" or "MISSING", canFetch and "available" or "MISSING"))
    ScriptsTab:CreateDropdown({
        Name = "Loader preset",
        Options = options,
        Default = selected.name,
        Callback = function(name)
            choose(byName[name])
        end,
    })
    urlBox = ScriptsTab:CreateTextbox({
        Name = "Loader URL",
        Default = selected.url or "",
        Placeholder = "https://example.com/loader.lua",
        MaxWidth = 260,
    })
    noteLabel = ScriptsTab:CreateLabel(selected.note or "")
    statusLabel = ScriptsTab:CreateLabel("Ready. Pick a preset or paste a direct URL.")
    local function codeFor(preset, url)
        if preset.code then
            return preset.code
        end
        url = trim(url)
        if url == "" then
            return nil, "Enter a loader URL first."
        end
        if not url:lower():match("^https://") then
            return nil, "Only direct https:// URLs are accepted."
        end
        return string.format('loadstring(game:HttpGet(%q))()', url)
    end
    local function compileAndRun(source, label)
        if type(loadstring) ~= "function" then
            busy = false
            setStatus("This executor does not expose loadstring.")
            return
        end
        local callOk, chunk, compileError = pcall(loadstring, source, "MAS_External_" .. label:gsub("[^%w_]", "_"))
        if not callOk or type(chunk) ~= "function" then
            busy = false
            local message = callOk and compileError or chunk
            if message == nil then
                message = "loadstring returned no chunk"
            end
            setStatus("Compile failed: " .. tostring(message))
            return
        end
        busy = false
        setStatus("Running " .. label .. "...")
        task.spawn(function()
            local ok, runError = pcall(chunk)
            if unloaded then
                return
            end
            if ok then
                setStatus(label .. " returned.")
            else
                setStatus(label .. " error: " .. tostring(runError))
            end
        end)
    end
    local function loadSelected()
        if busy then
            return
        end
        if selected.wrap then
            if type(loadstring) ~= "function" then
                setStatus("This executor does not expose loadstring.")
                return
            end
            if not NS.httpGetFunction() then
                setStatus("This loader needs game:HttpGet.")
                return
            end
            local wrapped, wrapError = codeFor(selected, urlBox:Get())
            if not wrapped then
                setStatus(wrapError)
                return
            end
            busy = true
            compileAndRun(wrapped, selected.name)
            return
        end
        if selected.code then
            busy = true
            compileAndRun(selected.code, selected.name)
            return
        end
        if type(loadstring) ~= "function" then
            setStatus("This executor does not expose loadstring.")
            return
        end
        local usedHttp = NS.httpGetFunction()
        if not usedHttp then
            setStatus("This executor does not expose game:HttpGet.")
            return
        end
        local sourceCode, codeError = codeFor(selected, urlBox:Get())
        if not sourceCode then
            setStatus(codeError)
            return
        end
        local url = trim(urlBox:Get())
        busy = true
        setStatus("Downloading " .. selected.name .. "...")
        task.spawn(function()
            local source, fetchError = NS.httpGetText(url)
            if type(source) ~= "string" then
                busy = false
                setStatus("Download failed: " .. tostring(fetchError))
                return
            end
            if unloaded then
                busy = false
                return
            end
            setStatus("Downloaded " .. string.format("%.1f KB", #source / 1024) .. " - running...")
            compileAndRun(source, selected.name)
        end)
    end
    local function copyLoader()
        local code, codeError = codeFor(selected, urlBox:Get())
        if not code then
            setStatus(codeError)
            return
        end
        if type(setclipboard) ~= "function" then
            setStatus("Clipboard unavailable in this executor.")
            return
        end
        if pcall(setclipboard, code) then
            setStatus("Loader code copied to the clipboard.")
        else
            setStatus("Could not copy the loader code.")
        end
    end
    ScriptsTab:CreateButton({Name = "Load script", Callback = loadSelected})
    ScriptsTab:CreateButton({Name = "Copy loader code", Callback = copyLoader})
    ScriptsTab:CreateLabel("Destroy GUI closes this window but does not stop a loader that is already running.")
    -- ----------------------------------------------------------------------
    -- Saved loader URLs. The list lives in the settings file next to the rest
    -- of the preferences, so a URL you use often survives a re-execute.
    -- ----------------------------------------------------------------------
    local savedUrls = {}
    if type(settings.savedUrls) == "table" then
        -- Copy out only the strings: a corrupt settings file must not put a
        -- table or number into the dropdown later on.
        for _, entry in ipairs(settings.savedUrls) do
            if type(entry) == "string" and entry:lower():match("^https://") and #savedUrls < 20 then
                savedUrls[#savedUrls + 1] = entry
            end
        end
    end
    settings.savedUrls = savedUrls
    -- saveUrlList touches savedList, which is created just below.
    local savedList
    local function saveUrlList(note)
        NS.saveSettings(note or "Loader URLs updated")
        if savedList then
            local options = {}
            if #savedUrls == 0 then
                options[1] = "No saved URLs yet"
            end
            for _, entry in ipairs(savedUrls) do
                options[#options + 1] = entry
            end
            local okKey = next(options)
            savedList:Refresh(options)
            if okKey then savedList:Set(options[1]) end
        end
    end
    ScriptsTab:CreateLabel("Saved loader URLs")
    savedList = ScriptsTab:CreateDropdown({
        Name = "Saved URLs",
        Options = (function()
            local options = {}
            if #savedUrls == 0 then
                options[1] = "No saved URLs yet"
            end
            for _, entry in ipairs(savedUrls) do
                options[#options + 1] = entry
            end
            return options
        end)(),
        Default = #savedUrls > 0 and savedUrls[1] or "No saved URLs yet",
        Callback = function(entry)
            if #savedUrls == 0 or entry == "No saved URLs yet" then
                return
            end
            if urlBox then
                urlBox:Set(entry)
            end
            selected = byName["Custom URL"] or selected
            setStatus("Loaded saved URL into the box.")
        end,
    })
    local function addSavedUrl()
        local url = trim(urlBox and urlBox:Get() or "")
        if not url:lower():match("^https://") then
            setStatus("Save a direct https:// URL to reuse it later.")
            return
        end
        for _, entry in ipairs(savedUrls) do
            if entry == url then
                setStatus("That URL is already saved.")
                return
            end
        end
        if #savedUrls >= 20 then
            table.remove(savedUrls, #savedUrls)
        end
        table.insert(savedUrls, 1, url)
        saveUrlList("Loader URL saved")
        setStatus("Saved. It is now first in the list.")
    end
    local function removeSavedUrl()
        local url = trim(urlBox and urlBox:Get() or "")
        for index = #savedUrls, 1, -1 do
            if savedUrls[index] == url then
                table.remove(savedUrls, index)
                saveUrlList("Loader URL removed")
                setStatus("Removed from saved URLs.")
                return
            end
        end
        setStatus("That URL is not in the saved list.")
    end
    ScriptsTab:CreateButton({Name = "Save current URL", Callback = addSavedUrl})
    ScriptsTab:CreateButton({Name = "Remove current URL", Callback = removeSavedUrl})
    ScriptsTab:CreateButton({Name = "Load saved URL", Callback = function()
        local url = trim(urlBox and urlBox:Get() or "")
        if url == "" then
            setStatus("Pick a saved URL from the list first.")
            return
        end
        loadSelected()
    end})
    ScriptsTab:CreateLabel("Saved URLs are stored in the settings file (MAS_Code_Interpreter_settings.json), newest first, up to 20 entries.")
end
NS.setupScriptsTab()
-- ==========================================================================
-- Multi-file Luau editor
--
-- Layout follows the Aether reference: open-file tabs, a breadcrumb with a
-- modified badge, a line-number gutter, and a status bar. Files are ordinary
-- executor files in MAS_Code (or any path you type); nothing is written until
-- Save/Save As is pressed.
-- ==========================================================================
local EDITOR_ROOT = "MAS_Code"
local EDITOR_TEXT_EXTENSIONS = {
    lua = true, luau = true, txt = true, md = true, json = true, toml = true,
    cfg = true, ini = true, yaml = true, yml = true, xml = true, html = true,
    css = true, js = true, ts = true, py = true, sh = true, bat = true, ps1 = true,
}
function NS.editorNormalizePath(path)
    local text = tostring(path or ""):gsub("\\", "/")
    if text == "" then
        return ""
    end
    text = text:gsub("/+", "/")
    -- Keep the drive/root prefix separate, then resolve . and .. segments.
    local prefix = ""
    local rest = text
    local drive = rest:match("^(%a:)/")
    if drive then
        prefix = drive .. "/"
        rest = rest:sub(4)
    elseif rest:sub(1, 1) == "/" then
        prefix = "/"
        rest = rest:sub(2)
    end
    local parts = {}
    for part in rest:gmatch("[^/]+") do
        if part == "." then
            -- no-op
        elseif part == ".." then
            if #parts > 0 and parts[#parts] ~= ".." then
                table.remove(parts)
            elseif prefix == "" then
                table.insert(parts, "..")
            end
        else
            table.insert(parts, part)
        end
    end
    local body = table.concat(parts, "/")
    if prefix ~= "" then
        if body == "" then
            return prefix
        end
        return prefix .. body
    end
    return body
end
function NS.editorPathParent(path)
    path = NS.editorNormalizePath(path)
    if path == "" or path == "/" or path:match("^%a:/$") then
        return nil
    end
    local parent = path:match("^(.*)/[^/]+$")
    if parent == "" then
        return "/"
    end
    if not parent then
        return nil
    end
    if parent:match("^%a:$") then
        return parent .. "/"
    end
    return parent
end
function NS.editorPathBase(path)
    path = NS.editorNormalizePath(path)
    if path == "/" or path:match("^%a:/$") then
        return path
    end
    return path:match("([^/]+)$") or path
end
function NS.editorJoinPath(folder, name)
    name = NS.editorNormalizePath(name)
    if name == "" then
        return NS.editorNormalizePath(folder)
    end
    if name:sub(1, 1) == "/" or name:match("^%a:/") then
        return name
    end
    folder = NS.editorNormalizePath(folder)
    if folder == "" then
        return NS.editorNormalizePath(name)
    end
    if folder == "/" then
        return NS.editorNormalizePath("/" .. name)
    end
    if folder:sub(-1) == "/" then
        return NS.editorNormalizePath(folder .. name)
    end
    return NS.editorNormalizePath(folder .. "/" .. name)
end
function NS.editorResolvePath(path, folder)
    local text = tostring(path or ""):gsub("^%s+", ""):gsub("%s+$", "")
    text = NS.editorNormalizePath(text)
    if text == "" then
        return nil
    end
    if text:sub(1, 1) == "/" or text:match("^%a:/") then
        return text
    end
    local joined = NS.editorJoinPath(folder, text)
    if joined == "" then
        return nil
    end
    return joined
end
function NS.editorHasExtension(path)
    return NS.editorPathBase(path):match("%.[%w]+$") ~= nil
end
function NS.editorEnsureExtension(path, extension)
    if NS.editorHasExtension(path) then
        return path
    end
    return path .. extension
end
function NS.editorIsTextFile(name)
    local extension = tostring(name or ""):lower():match("%.([%w]+)$")
    return extension ~= nil and EDITOR_TEXT_EXTENSIONS[extension] == true
end
-- The editor reads its palette from this table and restyles live when a UI
-- style is picked in Settings, so it is state rather than a fixed snapshot.
-- setupEditorTab fills it in from VLib.Theme before building anything.
EditorTheme = EditorTheme or {}
function NS.setupEditorTab()
    if not EditorTab or not EditorTab._page then
        return
    end
    local T = VLib.Theme or {
        Background = Color3.fromRGB(16, 16, 16),
        Secondary = Color3.fromRGB(27, 27, 27),
        Element = Color3.fromRGB(34, 34, 34),
        ElementHover = Color3.fromRGB(42, 42, 42),
        Stroke = Color3.fromRGB(171, 171, 171),
        Text = Color3.fromRGB(255, 255, 255),
        SubText = Color3.fromRGB(175, 175, 175),
        Accent = Color3.fromRGB(100, 160, 255),
    }
    -- The base palette lives in EditorTheme so a UI style can repaint it later.
    -- Only the element greys the shared theme has no slot for stay fixed.
    EditorTheme.PanelBg = EditorTheme.PanelBg or Color3.fromRGB(10, 12, 15)
    EditorTheme.PanelSoft = EditorTheme.PanelSoft or Color3.fromRGB(13, 16, 20)
    EditorTheme.EditorBg = EditorTheme.EditorBg or Color3.fromRGB(8, 10, 13)
    EditorTheme.SidebarBg = EditorTheme.SidebarBg or Color3.fromRGB(11, 13, 17)
    EditorTheme.GutterBg = EditorTheme.GutterBg or Color3.fromRGB(13, 16, 20)
    EditorTheme.Element = EditorTheme.Element or Color3.fromRGB(19, 23, 29)
    EditorTheme.ElementHover = EditorTheme.ElementHover or Color3.fromRGB(27, 32, 40)
    EditorTheme.Border = EditorTheme.Border or Color3.fromRGB(36, 42, 51)
    EditorTheme.Text = T.Text or Color3.fromRGB(255, 255, 255)
    EditorTheme.Muted = T.SubText or Color3.fromRGB(175, 175, 175)
    EditorTheme.Faint = EditorTheme.Faint or Color3.fromRGB(112, 122, 136)
    EditorTheme.LineNumber = EditorTheme.LineNumber or Color3.fromRGB(138, 150, 168)
    -- Shared by the gutter, the colour layer, the font probe and caret math.
    EditorTheme.CodeTextSize = EditorTheme.CodeTextSize or 15
    EditorTheme.Accent = T.Accent or Color3.fromRGB(100, 160, 255)
    local PANEL_BG = EditorTheme.PanelBg
    local PANEL_SOFT = EditorTheme.PanelSoft
    local EDITOR_BG = EditorTheme.EditorBg
    local SIDEBAR_BG = EditorTheme.SidebarBg
    local GUTTER_BG = EditorTheme.GutterBg
    local ELEMENT = EditorTheme.Element
    local ELEMENT_HOVER = EditorTheme.ElementHover
    local BORDER = EditorTheme.Border
    local TEXT = EditorTheme.Text
    local MUTED = EditorTheme.Muted
    local FAINT = EditorTheme.Faint
    ACCENT = EditorTheme.Accent
    local ERROR_COLOR = Color3.fromRGB(255, 118, 118)
    local WARN_COLOR = Color3.fromRGB(255, 184, 107)
    local CODE_FONT = Enum.Font.Code
    local UI_FONT = Enum.Font.Gotham
    local UI_FONT_BOLD = Enum.Font.GothamSemibold
    -- LINE_HEIGHT starts at the code text size and is replaced below by the
    -- measured row pitch at EditorTheme.CodeTextSize, so every band steps with
    -- the painted glyphs.
    local LINE_HEIGHT = EditorTheme.CodeTextSize
    local SELECTION_COLOR = Color3.fromRGB(56, 94, 165)
    local SELECTION_TRANSPARENCY = 0.35
    local CARET_COLOR = Color3.fromRGB(226, 232, 240)
    -- Roblox refuses TextBox.Text at 200,000 characters and above, so that is
    -- the real ceiling for what the editor can show, not the 2 MB disk limit.
    local MAX_EDITOR_CHARS = 195000
    ----------------------------------------------------------------
    -- Luau syntax highlighting
    -- A RichText label sits on top of the TextBox and paints the same
    -- glyphs in token colours. The TextBox keeps its plain text, so the
    -- native caret, selection and scrolling keep working untouched.
    ----------------------------------------------------------------
    local SYN_KEYWORD = "#C792EA"
    local SYN_STRING = "#C3E88D"
    local SYN_NUMBER = "#F78C6C"
    local SYN_COMMENT = "#8294AC"
    local SYN_GLOBAL = "#82AAFF"
    local SYN_TYPE = "#FFCB6B"
    local SYN_OPERATOR = "#89DDFF"
    -- The colour layer paints in line chunks, so every file the editor can hold
    -- keeps its colours, up to the same 195,000-character cap as TextBox.Text.
    -- Long files repaint after a short delay so typing stays smooth.
    local HIGHLIGHT_LIMIT = MAX_EDITOR_CHARS
    local HIGHLIGHT_EAGER = 12000
    local SYN_KEYWORDS = {}
    local SYN_GLOBALS = {}
    local SYN_TYPES = {}
    local function fillWordSet(target, words)
        for word in string.gmatch(words, "%S+") do
            target[word] = true
        end
    end
    fillWordSet(SYN_KEYWORDS, "and break continue do else elseif end export false for function if in local nil not or repeat return then true type until while")
    fillWordSet(SYN_GLOBALS, "assert collectgarbage error getfenv getmetatable ipairs load loadstring newproxy next pairs pcall print rawequal rawget rawlen rawset require select setfenv setmetatable tonumber tostring typeof unpack warn xpcall tick time task coroutine debug math os string table utf8 bit32 buffer game workspace script shared Enum Instance getgenv hookfunction getconnections firesignal identifyexecutor writefile readfile appendfile listfiles isfile isfolder makefolder delfile delfolder getcustomasset setclipboard getclipboard request syn cloneref checkcaller firetouchinterest")
    fillWordSet(SYN_TYPES, "Vector2 Vector3 Vector2int16 Vector3int16 CFrame Color3 ColorSequence ColorSequenceKeypoint NumberRange NumberSequence NumberSequenceKeypoint Ray RaycastParams Rect Region3 Region3int16 TweenInfo UDim UDim2 BrickColor Random DateTime PhysicalProperties OverlapParams Font Axes Faces PathWaypoint CatalogSearchParams")
    local SYN_OPERATORS = {
        ["+"] = true, ["-"] = true, ["*"] = true, ["/"] = true, ["%"] = true, ["^"] = true, ["#"] = true,
        ["="] = true, ["<"] = true, [">"] = true, ["~"] = true, ["."] = true, [".."] = true, ["..."] = true,
        ["//"] = true, ["=="] = true, ["~="] = true, ["<="] = true, [">="] = true, ["+="] = true, ["-="] = true,
        ["*="] = true, ["/="] = true, ["%="] = true, ["^="] = true, ["::"] = true, ["->"] = true, ["//="] = true,
    }
    local SYN_ESCAPES = { ["&"] = "&amp;", ["<"] = "&lt;", [">"] = "&gt;" }
    local function synEscape(text)
        if not text:find("[&<>]") then
            return text
        end
        return (string.gsub(text, "[&<>]", SYN_ESCAPES))
    end
    local function synIsDigit(byte)
        return byte ~= nil and byte >= 48 and byte <= 57
    end
    local function synIsIdentStart(byte)
        return byte ~= nil and ((byte >= 65 and byte <= 90) or (byte >= 97 and byte <= 122) or byte == 95)
    end
    local function synIsIdent(byte)
        return synIsIdentStart(byte) or synIsDigit(byte)
    end
    local highlightLineCache = {}
    -- Converts Luau source into RichText: every token that has a colour is
    -- wrapped in a font tag, everything else stays escaped plain text.
    local function syntaxHighlight(source)
        local function scanTokens(src, strict)
            local pieces = {}
            local length = #src
            local sb = string.byte
            local sub = string.sub
            local match = string.match
            local find = string.find
            local function push(text, color)
                if text == "" then
                    return
                end
                if color then
                    pieces[#pieces + 1] = "<font color=\"" .. color .. "\">" .. synEscape(text) .. "</font>"
                else
                    pieces[#pieces + 1] = synEscape(text)
                end
            end
            local open = false
            local index = 1
            while index <= length do
                local byte = sb(src, index)
                if byte == 45 and sb(src, index + 1) == 45 then
                    local equals = match(src, "^%-%-%[(=*)%[", index)
                    local stop
                    if equals then
                        local closing = "]" .. equals .. "]"
                        local found = find(src, closing, index + 4 + #equals, true)
                        if not found then
                            if strict then
                                open = true
                                break
                            end
                            stop = length
                        else
                            stop = found + #closing - 1
                        end
                    else
                        local newline = find(src, "\n", index, true)
                        stop = (newline and newline - 1) or length
                        if stop < index then
                            stop = index + 1
                        end
                    end
                    push(sub(src, index, stop), SYN_COMMENT)
                    index = stop + 1
                elseif byte == 34 or byte == 39 then
                    local cursor = index + 1
                    while cursor <= length do
                        local current = sb(src, cursor)
                        if current == 92 then
                            cursor = cursor + 2
                        elseif current == byte or current == 10 then
                            break
                        else
                            cursor = cursor + 1
                        end
                    end
                    local stop = cursor
                    if stop > length then
                        stop = length
                    end
                    push(sub(src, index, stop), SYN_STRING)
                    index = stop + 1
                elseif byte == 91 and match(src, "^%[(=*)%[", index) then
                    local equals = match(src, "^%[(=*)%[", index)
                    local closing = "]" .. equals .. "]"
                    local found = find(src, closing, index + 2 + #equals, true)
                    local stop
                    if not found then
                        if strict then
                            open = true
                            break
                        end
                        stop = length
                    else
                        stop = found + #closing - 1
                    end
                    push(sub(src, index, stop), SYN_STRING)
                    index = stop + 1
                elseif byte >= 48 and byte <= 57 then
                    local number = match(src, "^[0-9%.%w_]+", index)
                    local stop = index + #number - 1
                    push(sub(src, index, stop), SYN_NUMBER)
                    index = stop + 1
                elseif synIsIdentStart(byte) then
                    local word = match(src, "^[%w_]+", index)
                    local cursor = index + #word
                    local color = nil
                    if SYN_KEYWORDS[word] then
                        color = SYN_KEYWORD
                    elseif SYN_TYPES[word] then
                        color = SYN_TYPE
                    elseif SYN_GLOBALS[word] then
                        color = SYN_GLOBAL
                    else
                        local peek = cursor
                        while peek <= length and sb(src, peek) == 32 do
                            peek = peek + 1
                        end
                        if peek <= length and sb(src, peek) == 40 then
                            color = SYN_GLOBAL
                        end
                    end
                    push(word, color)
                    index = cursor
                elseif byte == 32 or byte == 9 or byte == 10 or byte == 13 then
                    local cursor = index + 1
                    while cursor <= length do
                        local current = sb(src, cursor)
                        if current ~= 32 and current ~= 9 and current ~= 10 and current ~= 13 then
                            break
                        end
                        cursor = cursor + 1
                    end
                    push(sub(src, index, cursor - 1))
                    index = cursor
                else
                    local nextByte = sb(src, index + 1)
                    local token = nil
                    if nextByte then
                        if sb(src, index + 2) then
                            local three = sub(src, index, index + 2)
                            if SYN_OPERATORS[three] then
                                token = three
                            end
                        end
                        if not token then
                            local two = sub(src, index, index + 1)
                            if SYN_OPERATORS[two] then
                                token = two
                            end
                        end
                    end
                    if not token then
                        local char = sub(src, index, index)
                        if SYN_OPERATORS[char] then
                            token = char
                        end
                    end
                    if token then
                        push(token, SYN_OPERATOR)
                        index = index + #token
                    else
                        push(sub(src, index, index))
                        index = index + 1
                    end
                end
            end
            return pieces, open
        end
        local function highlight(source)
            local find = string.find
            local sub = string.sub
            local pieces = {}
            local index = 1
            local length = #source
            while index <= length do
                local nl = find(source, "\n", index, true)
                local lineText = sub(source, index, nl and nl or length)
                local cached = highlightLineCache[lineText]
                if cached then
                    for i = 1, #cached do
                        pieces[#pieces + 1] = cached[i]
                    end
                else
                    local linePieces, open = scanTokens(lineText, true)
                    if open then
                        local restPieces = scanTokens(sub(source, index), false)
                        for i = 1, #restPieces do
                            pieces[#pieces + 1] = restPieces[i]
                        end
                        break
                    end
                    highlightLineCache[lineText] = linePieces
                    for i = 1, #linePieces do
                        pieces[#pieces + 1] = linePieces[i]
                    end
                end
                if nl then
                    index = nl + 1
                else
                    break
                end
            end
            return table.concat(pieces)
        end
        return highlight(source)
    end
    -- Editor state lives above the controls: callbacks close over these locals.
    local currentFolder = EDITOR_ROOT
    local buffers = {}
    local bufferOrder = {}
    local activePath = nil
    local selectedPath = nil
    local loadingEditor = false
    local lastDeleteAt = 0
    local lastDeletePath = nil
    local closeArmedPath = nil
    local closeArmedAt = 0
    local statusMessageUntil = 0
    local layoutLines = -1
    local layoutHeight = -1
    local editor
    local codeLayer
    local function make(className, props)
        local instance = Instance.new(className)
        local parent = nil
        for key, value in pairs(props or {}) do
            if key == "Parent" then
                parent = value
            else
                instance[key] = value
            end
        end
        if parent then
            instance.Parent = parent
        end
        return instance
    end
    local function rounded(parent, radius)
        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(0, radius or 4)
        corner.Parent = parent
        return corner
    end
    local function outline(parent, color, transparency)
        local line = Instance.new("UIStroke")
        line.Color = color or BORDER
        line.Transparency = transparency or 0.75
        line.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
        line.Parent = parent
        return line
    end
    -- Forward declarations: the controls below close over these names, and the
    -- implementations follow after the panel has been assembled.
    local refreshTabs, refreshFileList, setStatus, updateChrome, updateEditorLayout, showEditorInfo
    local editorInfoShown = false
    local applyHighlight, scheduleHighlight, updateCaret, updateSelection
    local showBuffer, openFile, closeBuffer, saveActive, saveAs, newBuffer, newFolder
    local renameSelection, deleteSelection, goToPath, checkSyntax, runActive, execSnippet, updateEditorPaths, completion
    -- consoleClear is called from the console buttons and from the Clear path;
    -- consoleHook is the wrapped print/warn/error pair installed by setupConsole.
    local consoleClear, consoleHook
    local function makeButton(parent, text, callback, accent)
        local base = accent and ACCENT or ELEMENT
        local hover = accent and Color3.fromRGB(132, 184, 255) or ELEMENT_HOVER
        local button = make("TextButton", {
            Text = text or "",
            AutoButtonColor = false,
            BackgroundColor3 = base,
            BorderSizePixel = 0,
            Font = UI_FONT_BOLD,
            TextSize = 10,
            TextColor3 = accent and PANEL_BG or TEXT,
            TextTruncate = Enum.TextTruncate.AtEnd,
            Parent = parent,
        })
        rounded(button, 4)
        outline(button, BORDER, accent and 0.55 or 0.7)
        button.MouseEnter:Connect(function()
            button.BackgroundColor3 = hover
        end)
        button.MouseLeave:Connect(function()
            button.BackgroundColor3 = base
        end)
        button.Activated:Connect(function()
            if not callback then
                return
            end
            local ok, err = pcall(callback)
            if not ok then
                if setStatus then
                    setStatus("Editor action failed: " .. tostring(err), true)
                end
            end
        end)
        return button
    end
    local function makeTextInput(parent, placeholder, font)
        local wrap = make("Frame", {
            BackgroundColor3 = EDITOR_BG,
            BorderSizePixel = 0,
            Parent = parent,
        })
        rounded(wrap, 4)
        local line = outline(wrap, BORDER, 0.7)
        local box = make("TextBox", {
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            Text = "",
            PlaceholderText = placeholder or "",
            PlaceholderColor3 = FAINT,
            Font = font or UI_FONT,
            TextColor3 = TEXT,
            TextSize = 10,
            ClearTextOnFocus = false,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextYAlignment = Enum.TextYAlignment.Center,
            Size = UDim2.new(1, -10, 1, 0),
            Position = UDim2.new(0, 5, 0, 0),
            Parent = wrap,
        })
        box.Focused:Connect(function()
            line.Color = ACCENT
            line.Transparency = 0.15
        end)
        box.FocusLost:Connect(function()
            line.Color = BORDER
            line.Transparency = 0.7
        end)
        return box, wrap
    end
    EditorTab._order = (EditorTab._order or 0) + 1
    local panel = make("Frame", {
        Name = "MAS_CodeEditor",
        -- The children below use scale sizes and positions relative to this
        -- panel, so AutomaticSize.Y collapsed it to a thin strip. The height
        -- is set from the page viewport instead (fitEditorPanel below).
        Size = UDim2.new(1, 0, 0, 600),
        BackgroundColor3 = PANEL_BG,
        BorderSizePixel = 0,
        LayoutOrder = EditorTab._order,
        ClipsDescendants = true,
        Parent = EditorTab._page,
    })
    rounded(panel, 6)
    outline(panel, BORDER, 0.45)
    ----------------------------------------------------------------
    -- Open-file tabs
    ----------------------------------------------------------------
    local tabsRow = make("Frame", {
        Name = "Tabs",
        Size = UDim2.new(1, 0, 0, 34),
        BackgroundColor3 = PANEL_BG,
        BorderSizePixel = 0,
        Parent = panel,
    })
    local tabsScroll = make("ScrollingFrame", {
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Size = UDim2.new(1, -32, 1, 0),
        CanvasSize = UDim2.new(),
        AutomaticCanvasSize = Enum.AutomaticSize.X,
        ScrollingDirection = Enum.ScrollingDirection.X,
        ScrollBarThickness = 0,
        ClipsDescendants = true,
        Parent = tabsRow,
    })
    make("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal,
        SortOrder = Enum.SortOrder.LayoutOrder,
        VerticalAlignment = Enum.VerticalAlignment.Center,
        Padding = UDim.new(0, 0),
        Parent = tabsScroll,
    })
    make("UIPadding", { PaddingLeft = UDim.new(0, 4), Parent = tabsScroll })
    local tabAdd = make("TextButton", {
        Text = "+",
        AutoButtonColor = false,
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Font = UI_FONT,
        TextSize = 17,
        TextColor3 = FAINT,
        Position = UDim2.new(1, -30, 0, 0),
        Size = UDim2.new(0, 30, 1, 0),
        Parent = tabsRow,
    })
    tabAdd.MouseEnter:Connect(function()
        tabAdd.TextColor3 = ACCENT
    end)
    tabAdd.MouseLeave:Connect(function()
        tabAdd.TextColor3 = FAINT
    end)
    tabAdd.Activated:Connect(function()
        newBuffer(false)
    end)
    ----------------------------------------------------------------
    -- Breadcrumb and editor tools
    ----------------------------------------------------------------
    local crumb = make("Frame", {
        Name = "Breadcrumb",
        Position = UDim2.new(0, 0, 0, 34),
        Size = UDim2.new(1, 0, 0, 32),
        BackgroundColor3 = PANEL_BG,
        BorderSizePixel = 0,
        Parent = panel,
    })
    make("Frame", {
        Size = UDim2.new(1, 0, 0, 1),
        Position = UDim2.new(0, 0, 1, -1),
        BackgroundColor3 = BORDER,
        BorderSizePixel = 0,
        Parent = crumb,
    })
    local crumbLeft = make("Frame", {
        BackgroundTransparency = 1,
        Position = UDim2.new(0, 10, 0, 0),
        Size = UDim2.new(1, -270, 1, 0),
        ClipsDescendants = true,
        Parent = crumb,
    })
    make("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal,
        VerticalAlignment = Enum.VerticalAlignment.Center,
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 6),
        Parent = crumbLeft,
    })
    make("TextLabel", {
        Text = "workspace",
        Font = UI_FONT_BOLD,
        TextSize = 9,
        TextColor3 = FAINT,
        BackgroundTransparency = 1,
        AutomaticSize = Enum.AutomaticSize.X,
        Size = UDim2.new(0, 0, 1, 0),
        Parent = crumbLeft,
    })
    make("TextLabel", {
        Text = "›",
        Font = UI_FONT,
        TextSize = 11,
        TextColor3 = BORDER,
        BackgroundTransparency = 1,
        AutomaticSize = Enum.AutomaticSize.X,
        Size = UDim2.new(0, 0, 1, 0),
        Parent = crumbLeft,
    })
    local breadcrumbFile = make("TextLabel", {
        Text = "No file open",
        Font = UI_FONT,
        TextSize = 10,
        TextColor3 = MUTED,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        BackgroundTransparency = 1,
        Size = UDim2.new(0, 160, 1, 0),
        Parent = crumbLeft,
    })
    local modifiedPill = make("TextLabel", {
        Text = "MODIFIED",
        Font = CODE_FONT,
        TextSize = 7,
        TextColor3 = WARN_COLOR,
        BackgroundColor3 = Color3.fromRGB(47, 36, 23),
        BorderSizePixel = 0,
        Size = UDim2.new(0, 58, 0, 15),
        Visible = false,
        Parent = crumbLeft,
    })
    rounded(modifiedPill, 3)
    local crumbTools = make("Frame", {
        BackgroundTransparency = 1,
        Position = UDim2.new(1, -258, 0, 0),
        Size = UDim2.new(0, 250, 1, 0),
        Parent = crumb,
    })
    make("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal,
        HorizontalAlignment = Enum.HorizontalAlignment.Right,
        VerticalAlignment = Enum.VerticalAlignment.Center,
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 4),
        Parent = crumbTools,
    })
    local saveButton = makeButton(crumbTools, "Save", function() saveActive() end)
    saveButton.Size = UDim2.new(0, 44, 0, 20)
    saveButton.LayoutOrder = 1
    local saveAsButton = makeButton(crumbTools, "Save As", function() saveAs() end)
    saveAsButton.Size = UDim2.new(0, 58, 0, 20)
    saveAsButton.LayoutOrder = 2
    local checkButton = makeButton(crumbTools, "Check", function() checkSyntax() end)
    checkButton.Size = UDim2.new(0, 46, 0, 20)
    checkButton.LayoutOrder = 3
    local execButton = makeButton(crumbTools, "Exec", function() execSnippet() end)
    execButton.Size = UDim2.new(0, 38, 0, 20)
    execButton.LayoutOrder = 4
    local runButton = makeButton(crumbTools, "Run", function() runActive() end, true)
    runButton.Size = UDim2.new(0, 38, 0, 20)
    runButton.LayoutOrder = 5
    -- Body: file rail + editor + console. The editor used to stretch to the
    -- status bar and always stopped short of it - the panel's 520 fixed height
    -- is shorter than the tab page, so the rows underneath the editor were dead
    -- space. The console now owns that band and the fixed height is gone.
    local CONSOLE_HEIGHT = 148
    local body = make("Frame", {
        Position = UDim2.new(0, 0, 0, 66),
        Size = UDim2.new(1, 0, 1, -88 - CONSOLE_HEIGHT),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Parent = panel,
    })
    local sidebar = make("Frame", {
        Size = UDim2.new(0, 176, 1, 0),
        BackgroundColor3 = SIDEBAR_BG,
        BorderSizePixel = 0,
        Parent = body,
    })
    rounded(sidebar, 5)
    outline(sidebar, BORDER, 0.65)
    local pathBox, pathWrap = makeTextInput(sidebar, "folder path", CODE_FONT)
    pathWrap.Position = UDim2.new(0, 6, 0, 6)
    pathWrap.Size = UDim2.new(1, -40, 0, 24)
    local goButton = makeButton(sidebar, "→", function() goToPath() end)
    goButton.Position = UDim2.new(1, -30, 0, 6)
    goButton.Size = UDim2.new(0, 24, 0, 24)
    local upButton = makeButton(sidebar, "Up", function()
        local parent = NS.editorPathParent(currentFolder)
        if not parent then
            setStatus("Already at the top of this path.", true)
            return
        end
        currentFolder = parent
        selectedPath = nil
        refreshFileList()
        setStatus("Folder: " .. currentFolder)
    end)
    upButton.Position = UDim2.new(0, 6, 0, 34)
    upButton.Size = UDim2.new(0, 48, 0, 20)
    local refreshButton = makeButton(sidebar, "Refresh", function()
        refreshFileList()
        setStatus("File list refreshed.")
    end)
    refreshButton.Position = UDim2.new(0, 58, 0, 34)
    refreshButton.Size = UDim2.new(0, 58, 0, 20)
    ;(function(button)
        button.Position = UDim2.new(0, 120, 0, 34)
        button.Size = UDim2.new(0, 50, 0, 20)
    end)(makeButton(sidebar, "Find", function()
        if EditorTab.findToggle then
            EditorTab.findToggle()
        end
    end))
    local fileList = make("ScrollingFrame", {
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Position = UDim2.new(0, 6, 0, 60),
        Size = UDim2.new(1, -12, 1, -134),
        CanvasSize = UDim2.new(),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        ScrollingDirection = Enum.ScrollingDirection.Y,
        ScrollBarThickness = 2,
        ScrollBarImageColor3 = BORDER,
        ScrollBarImageTransparency = 0.4,
        ClipsDescendants = true,
        Parent = sidebar,
    })
    make("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 1),
        Parent = fileList,
    })
    local nameBox, nameWrap = makeTextInput(sidebar, "new name / path", CODE_FONT)
    nameWrap.Position = UDim2.new(0, 6, 1, -66)
    nameWrap.Size = UDim2.new(1, -12, 0, 22)
    local newFileButton = makeButton(sidebar, "New file", function() newBuffer(true) end)
    newFileButton.Position = UDim2.new(0, 6, 1, -40)
    newFileButton.Size = UDim2.new(0.5, -9, 0, 18)
    local newFolderButton = makeButton(sidebar, "Folder", function() newFolder() end)
    newFolderButton.Position = UDim2.new(0.5, 3, 1, -40)
    newFolderButton.Size = UDim2.new(0.5, -9, 0, 18)
    local renameButton = makeButton(sidebar, "Rename", function() renameSelection() end)
    renameButton.Position = UDim2.new(0, 6, 1, -18)
    renameButton.Size = UDim2.new(0.5, -9, 0, 18)
    local deleteButton = makeButton(sidebar, "Delete", function() deleteSelection() end)
    deleteButton.Position = UDim2.new(0.5, 3, 1, -18)
    deleteButton.Size = UDim2.new(0.5, -9, 0, 18)
    local editorPane = make("Frame", {
        Position = UDim2.new(0, 184, 0, 0),
        Size = UDim2.new(1, -184, 1, 0),
        BackgroundColor3 = EDITOR_BG,
        BorderSizePixel = 0,
        Parent = body,
    })
    rounded(editorPane, 5)
    outline(editorPane, BORDER, 0.55)
    local hint = make("TextLabel", {
        Text = "No file open\nPress + for a new script, or open one from Files.",
        Font = UI_FONT,
        TextSize = 12,
        TextColor3 = FAINT,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Center,
        TextYAlignment = Enum.TextYAlignment.Center,
        BackgroundTransparency = 1,
        Active = false,
        ZIndex = 0,
        Size = UDim2.new(1, -40, 1, -20),
        Position = UDim2.new(0, 20, 0, 10),
        Visible = true,
        Parent = editorPane,
    })
    local editorScroll = make("ScrollingFrame", {
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Size = UDim2.new(1, 0, 1, 0),
        CanvasSize = UDim2.new(),
        ScrollingDirection = Enum.ScrollingDirection.Y,
        ScrollBarThickness = 3,
        ScrollBarImageColor3 = BORDER,
        ScrollBarImageTransparency = 0.25,
        ClipsDescendants = true,
        ZIndex = 1,
        Parent = editorPane,
    })
    local content = make("Frame", {
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Size = UDim2.new(1, 0, 0, 320),
        Parent = editorScroll,
    })
    local gutterBg = make("Frame", {
        BackgroundColor3 = GUTTER_BG,
        BorderSizePixel = 0,
        Size = UDim2.new(0, 49, 0, 320),
        ZIndex = 1,
        Parent = content,
    })
    local gutter = make("TextButton", {
        Text = "1",
        AutoButtonColor = false,
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Font = CODE_FONT,
        TextSize = EditorTheme.CodeTextSize,
        TextColor3 = EditorTheme.LineNumber,
        TextXAlignment = Enum.TextXAlignment.Right,
        TextYAlignment = Enum.TextYAlignment.Top,
        TextWrapped = false,
        Position = UDim2.new(0, 0, 0, 8),
        Size = UDim2.new(0, 48, 0, 304),
        ZIndex = 2,
        Parent = content,
    })
    gutter.Activated:Connect(function()
        pcall(function() editor:CaptureFocus() end)
    end)
    local gutterBorder = make("Frame", {
        BackgroundColor3 = BORDER,
        BorderSizePixel = 0,
        Position = UDim2.new(0, 48, 0, 0),
        Size = UDim2.new(0, 1, 0, 320),
        ZIndex = 3,
        Parent = content,
    })
    -- 13px inside a CanvasGroup read as blurry; the page renders directly now,
    -- so 14px matches the gutter and stays crisp.
    editor = make("TextBox", {
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Text = "",
        PlaceholderText = "",
        ClearTextOnFocus = false,
        MultiLine = true,
        TextWrapped = false,
        TextScaled = false,
        RichText = false,
        TextEditable = false,
        -- The box keeps the input, the caret bookkeeping and the selection
        -- state, but its own glyphs stay invisible: everything the user reads
        -- is painted by the RichText label below. One renderer of characters
        -- means the box and the colours can never draw a doubled line.
        TextTransparency = 1,
        Font = CODE_FONT,
        TextSize = EditorTheme.CodeTextSize,
        TextColor3 = TEXT,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Top,
        ClipsDescendants = true,
        Position = UDim2.new(0, 50, 0, 8),
        Size = UDim2.new(1, -50, 0, 304),
        ZIndex = 4,
        Parent = content,
    })
    -- A hidden TextBox cannot draw its own selection or caret, so both are
    -- plain rectangles: selection below the text, caret above it.
    local selectionLayer = make("Frame", {
        Name = "SelectionLayer",
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Size = UDim2.new(1, -50, 0, 304),
        Position = UDim2.new(0, 50, 0, 8),
        ClipsDescendants = true,
        ZIndex = 5,
        Parent = content,
    })
    -- A faint band marks the row that holds the caret. It scrolls with the
    -- content and stays under the selection and colour layers.
    EditorTab._currentLine = make("Frame", {
        Name = "CurrentLine",
        BackgroundColor3 = Color3.fromRGB(255, 255, 255),
        BackgroundTransparency = 0.955,
        BorderSizePixel = 0,
        Position = UDim2.new(0, 50, 0, 8),
        Size = UDim2.new(1, -50, 0, LINE_HEIGHT),
        Visible = false,
        ZIndex = 1,
        Parent = content,
    })
    local caret = make("Frame", {
        Name = "Caret",
        BackgroundColor3 = CARET_COLOR,
        BorderSizePixel = 0,
        Size = UDim2.new(0, 2, 0, LINE_HEIGHT),
        Position = UDim2.new(0, 50, 0, 8),
        Visible = false,
        ZIndex = 7,
        Parent = content,
    })
    -- Roblox draws at most 16,384 glyphs in one TextLabel, counted from its
    -- first character, so a single label cut long files off at that point.
    -- This frame holds stacked chunk labels that each stay under the limit.
    codeLayer = make("Frame", {
        Name = "CodeHighlight",
        BackgroundTransparency = 1,
        ClipsDescendants = true,
        Position = UDim2.new(0, 50, 0, 8),
        Size = UDim2.new(1, -50, 0, 304),
        ZIndex = 6,
        Parent = content,
    })
    local CODE_CHUNK_GLYPHS = 15000
    local CODE_CHUNK_RAW = 120000
    local codeChunkLabels = {}
    local codeChunkRows = {}
    -- Splits RichText into chunks of whole lines. Tags are never cut in half:
    -- colours are tracked per run and wrapped again inside each chunk.
    local splitCodeChunksCache = {}
    local function splitCodeChunks(richText)
        local cached = splitCodeChunksCache[richText]
        if cached then
            return cached
        end
        local index = 1
        local length = #richText
        local sb = string.byte
        local sub = string.sub
        local match = string.match
        local find = string.find
        local color = nil
        local function wrap(text, runColor)
            if runColor then
                return '<font color="' .. runColor .. '">' .. text .. "</font>"
            end
            return text
        end
        local chunks = {}
        local parts = {}
        local glyphs = 0
        local rawSize = 0
        local newlines = 0
        local endsWithNewline = false
        local startRow = 0
        local row = 0
        local function append(text, runColor)
            if text == "" then
                return
            end
            if glyphs == 0 then
                startRow = row
            end
            local wrapped = wrap(text, runColor)
            parts[#parts + 1] = wrapped
            rawSize = rawSize + #wrapped
            glyphs = glyphs + #text
            local endsNl = sub(text, -1) == "\n"
            if endsNl then
                newlines = newlines + 1
            end
            endsWithNewline = endsNl
        end
        local function flush()
            if glyphs == 0 then
                return
            end
            -- A chunk that does not end on a newline still occupies its last row.
            local rows = newlines + (endsWithNewline and 0 or 1)
            rows = math.max(rows, 1)
            chunks[#chunks + 1] = {
                text = table.concat(parts),
                startRow = startRow,
                rows = rows,
            }
            row = startRow + rows
            parts = {}
            glyphs = 0
            rawSize = 0
            newlines = 0
            endsWithNewline = false
        end
        local function consume(text, runColor)
            local at = 1
            local size = #text
            while at <= size do
                local nl = find(text, "\n", at, true)
                local stop = nl or size
                local piece = sub(text, at, stop)
                at = stop + 1
                while #piece > 0 do
                    local room = CODE_CHUNK_GLYPHS - glyphs
                    local rawRoom = CODE_CHUNK_RAW - rawSize
                    local wrappedPiece = #piece + (runColor and 29 or 0)
                    if #piece <= room and wrappedPiece <= rawRoom then
                        append(piece, runColor)
                        piece = ""
                    else
                        -- Break at the last newline that fits, so every chunk
                        -- starts on a line boundary.
                        local cutAt = 0
                        for k = math.min(room, #piece), 1, -1 do
                            if sb(piece, k) == 10 then
                                cutAt = k
                                break
                            end
                        end
                        if cutAt > 0 then
                            append(sub(piece, 1, cutAt), runColor)
                            flush()
                            piece = sub(piece, cutAt + 1)
                        elseif glyphs > 0 then
                            -- Start a fresh chunk for a line that does not fit.
                            flush()
                        else
                            -- One line is longer than a whole chunk: hard cut,
                            -- but never inside an escaped entity like &lt;.
                            local cut = CODE_CHUNK_GLYPHS
                            local partial = sub(piece, math.max(1, cut - 4), cut):match("&[%a]*$")
                            if partial then
                                cut = cut - #partial
                            end
                            if cut < 1 then
                                cut = 1
                            end
                            append(sub(piece, 1, cut), runColor)
                            flush()
                            piece = sub(piece, cut + 1)
                        end
                    end
                end
            end
        end
        while index <= length do
            local byte = sb(richText, index)
            if byte == 60 then
                local tag = match(richText, '^<font color="[^"]*">', index)
                if tag then
                    color = match(tag, '"(.-)"')
                    index = index + #tag
                elseif sub(richText, index, index + 6) == "</font>" then
                    color = nil
                    index = index + 7
                else
                    consume("<", color)
                    index = index + 1
                end
            else
                local nextTag = find(richText, "<", index, true) or length + 1
                consume(sub(richText, index, nextTag - 1), color)
                index = nextTag
            end
        end
        flush()
        splitCodeChunksCache[richText] = chunks
        return chunks
    end
    local function layoutCodeChunks()
        for chunkIndex, label in ipairs(codeChunkLabels) do
            local info = codeChunkRows[chunkIndex]
            if info then
                label.Position = UDim2.new(0, 0, 0, info.startRow * LINE_HEIGHT)
                label.Size = UDim2.new(1, 0, 0, info.rows * LINE_HEIGHT)
            end
        end
    end
    local function setCodeText(richText)
        local chunks = splitCodeChunks(richText or "")
        for chunkIndex, chunk in ipairs(chunks) do
            local label = codeChunkLabels[chunkIndex]
            if not label then
                label = make("TextLabel", {
                    Name = "CodeChunk" .. tostring(chunkIndex),
                    BackgroundTransparency = 1,
                    RichText = true,
                    Font = CODE_FONT,
                    TextSize = EditorTheme.CodeTextSize,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    TextYAlignment = Enum.TextYAlignment.Top,
                    TextWrapped = false,
                    TextColor3 = TEXT,
                    Active = false,
                    Selectable = false,
                    ZIndex = 6,
                    Size = UDim2.new(1, 0, 0, 0),
                    Parent = codeLayer,
                })
                codeChunkLabels[chunkIndex] = label
            end
            label.Text = chunk.text
            label.Visible = true
            codeChunkRows[chunkIndex] = { startRow = chunk.startRow, rows = chunk.rows }
        end
        for chunkIndex = #chunks + 1, #codeChunkLabels do
            codeChunkLabels[chunkIndex].Visible = false
            codeChunkRows[chunkIndex] = nil
        end
        layoutCodeChunks()
    end
    -- Font.Code does not always advance one row every 14 px, and the error is
    -- proportional to the line number: on a large file the selection bands and
    -- caret drifted down away from the glyphs. Measure the real row pitch once
    -- with an off-screen probe and use it for bands, caret, gutter height and
    -- scrolling, so all of them step exactly like the painted text.
    local function measureLinePitch()
        local probe = Instance.new("TextLabel")
        probe.BackgroundTransparency = 1
        probe.TextTransparency = 1
        probe.Font = CODE_FONT
        probe.TextSize = EditorTheme.CodeTextSize
        probe.RichText = true
        probe.TextWrapped = false
        probe.TextXAlignment = Enum.TextXAlignment.Left
        probe.TextYAlignment = Enum.TextYAlignment.Top
        probe.Size = UDim2.new(0, 2000, 0, 0)
        probe.Position = UDim2.new(0, -4000, 0, -4000)
        probe.Text = "A" .. string.rep("\nA", 199)
        probe.Parent = panel
        local ok, bounds = pcall(function()
            return probe.TextBounds
        end)
        local height = ok and bounds and bounds.Y or 0
        probe:Destroy()
        if height and height > 0 then
            return height / 200
        end
        return nil
    end
    local measuredPitch = measureLinePitch()
    if measuredPitch and measuredPitch > 4 and measuredPitch < 40 then
        LINE_HEIGHT = measuredPitch
    else
        task.defer(function()
            local retryPitch = measureLinePitch()
            if not unloaded and retryPitch and retryPitch > 4 and retryPitch < 40 then
                LINE_HEIGHT = retryPitch
                layoutHeight = -1
                updateEditorLayout()
            end
        end)
    end
    ----------------------------------------------------------------
    -- Status bar
    ----------------------------------------------------------------
    local statusBar = make("Frame", {
        Position = UDim2.new(0, 0, 1, -22),
        Size = UDim2.new(1, 0, 0, 22),
        BackgroundColor3 = PANEL_BG,
        BorderSizePixel = 0,
        Parent = panel,
    })
    make("Frame", {
        Size = UDim2.new(1, 0, 0, 1),
        BackgroundColor3 = BORDER,
        BorderSizePixel = 0,
        Parent = statusBar,
    })
    local statusPos = make("TextLabel", {
        Text = "Ln 1, Col 1",
        Font = CODE_FONT,
        TextSize = 9,
        TextColor3 = MUTED,
        TextXAlignment = Enum.TextXAlignment.Left,
        BackgroundTransparency = 1,
        Position = UDim2.new(0, 8, 0, 0),
        Size = UDim2.new(0, 96, 1, 0),
        Parent = statusBar,
    })
    make("TextLabel", {
        Text = "Luau  ·  UTF-8  ·  Spaces: 4",
        Font = CODE_FONT,
        TextSize = 9,
        TextColor3 = FAINT,
        TextXAlignment = Enum.TextXAlignment.Left,
        BackgroundTransparency = 1,
        Position = UDim2.new(0, 104, 0, 0),
        Size = UDim2.new(0, 220, 1, 0),
        Parent = statusBar,
    })
    local statusRight = make("TextLabel", {
        Text = "No file open",
        Font = CODE_FONT,
        TextSize = 9,
        TextColor3 = MUTED,
        TextXAlignment = Enum.TextXAlignment.Right,
        TextTruncate = Enum.TextTruncate.AtEnd,
        BackgroundTransparency = 1,
        Position = UDim2.new(0, 324, 0, 0),
        Size = UDim2.new(1, -332, 1, 0),
        Parent = statusBar,
    })
    ----------------------------------------------------------------
    -- Live console
    -- The band under the editor used to be empty: the panel had a fixed
    -- height, so every row past the editor was never painted by anything.
    -- The console fills it and mirrors print/warn/error as they happen.
    ----------------------------------------------------------------
    local consoleFrame = make("Frame", {
        Name = "Console",
        Position = UDim2.new(0, 0, 1, -CONSOLE_HEIGHT - 22),
        Size = UDim2.new(1, 0, 0, CONSOLE_HEIGHT),
        BackgroundColor3 = PANEL_SOFT,
        BorderSizePixel = 0,
        Parent = panel,
    })
    make("Frame", {
        Size = UDim2.new(1, 0, 0, 1),
        BackgroundColor3 = BORDER,
        BorderSizePixel = 0,
        Parent = consoleFrame,
    })
    local consoleHeader = make("Frame", {
        Name = "Header",
        Size = UDim2.new(1, 0, 0, 22),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Parent = consoleFrame,
    })
    make("TextLabel", {
        Text = "CONSOLE",
        Font = UI_FONT_BOLD,
        TextSize = 9,
        TextColor3 = FAINT,
        TextXAlignment = Enum.TextXAlignment.Left,
        BackgroundTransparency = 1,
        Position = UDim2.new(0, 10, 0, 0),
        Size = UDim2.new(0, 80, 1, 0),
        Parent = consoleHeader,
    })
    local consoleCount = make("TextLabel", {
        Text = "0 lines",
        Font = CODE_FONT,
        TextSize = 9,
        TextColor3 = FAINT,
        TextXAlignment = Enum.TextXAlignment.Left,
        BackgroundTransparency = 1,
        Position = UDim2.new(0, 74, 0, 0),
        Size = UDim2.new(0, 120, 1, 0),
        Parent = consoleHeader,
    })
    local consoleCopy = make("TextButton", {
        Text = "Copy",
        AutoButtonColor = false,
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Font = UI_FONT,
        TextSize = 9,
        TextColor3 = FAINT,
        Position = UDim2.new(1, -70, 0, 0),
        Size = UDim2.new(0, 34, 1, 0),
        Parent = consoleHeader,
    })
    local consoleClearButton = make("TextButton", {
        Text = "Clear",
        AutoButtonColor = false,
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Font = UI_FONT,
        TextSize = 9,
        TextColor3 = FAINT,
        Position = UDim2.new(1, -38, 0, 0),
        Size = UDim2.new(0, 34, 1, 0),
        Parent = consoleHeader,
    })
    for _, button in ipairs({ consoleCopy, consoleClearButton }) do
        button.MouseEnter:Connect(function()
            button.TextColor3 = ACCENT
        end)
        button.MouseLeave:Connect(function()
            button.TextColor3 = FAINT
        end)
    end
    local consoleLines = {}
    consoleClearButton.Activated:Connect(function()
        if consoleClear then consoleClear() end
    end)
    consoleCopy.Activated:Connect(function()
        if type(setclipboard) ~= "function" then
            setStatus("This executor has no setclipboard.", true)
            return
        end
        local texts = {}
        for index, row in ipairs(consoleLines) do
            texts[index] = row.Text
        end
        if #texts == 0 then
            setStatus("Console is empty.")
            return
        end
        if pcall(setclipboard, table.concat(texts, "\n")) then
            setStatus("Copied " .. tostring(#texts) .. " console lines.")
        else
            setStatus("Could not copy the console.", true)
        end
    end)
    local consoleScroll = make("ScrollingFrame", {
        Name = "Output",
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Position = UDim2.new(0, 0, 0, 22),
        Size = UDim2.new(1, 0, 1, -22),
        CanvasSize = UDim2.new(),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        ScrollingDirection = Enum.ScrollingDirection.Y,
        ScrollBarThickness = 3,
        ScrollBarImageColor3 = BORDER,
        ScrollBarImageTransparency = 0.3,
        ClipsDescendants = true,
        Parent = consoleFrame,
    })
    local consoleLayout = make("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 0),
        Parent = consoleScroll,
    })
    make("UIPadding", {
        PaddingLeft = UDim.new(0, 10),
        PaddingRight = UDim.new(0, 8),
        Parent = consoleScroll,
    })
    local consoleEmpty = make("TextLabel", {
        Text = "print(), warn() and errors from anything the editor runs show up here.",
        Font = UI_FONT,
        TextSize = 10,
        TextColor3 = FAINT,
        TextXAlignment = Enum.TextXAlignment.Left,
        BackgroundTransparency = 1,
        Size = UDim2.new(1, -8, 0, 18),
        LayoutOrder = 0,
        Parent = consoleScroll,
    })
    -- Kind -> colour, so a warning reads as a warning without reading the text.
    local CONSOLE_COLORS = {
        print = MUTED,
        info = MUTED,
        warn = WARN_COLOR,
        error = ERROR_COLOR,
        run = ACCENT,
    }
    local CONSOLE_LIMIT = 250
    local consoleOrder = 0
    local consoleShown = 0
    local function consolePush(kind, text)
        if consoleShown == 0 and consoleEmpty then
            consoleEmpty.Visible = false
        end
        consoleOrder = consoleOrder + 1
        local color = CONSOLE_COLORS[kind] or MUTED
        local row = make("TextLabel", {
            Text = tostring(text or ""),
            Font = CODE_FONT,
            TextSize = 11,
            TextColor3 = color,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextYAlignment = Enum.TextYAlignment.Top,
            TextWrapped = true,
            RichText = false,
            BackgroundTransparency = 1,
            AutomaticSize = Enum.AutomaticSize.Y,
            Size = UDim2.new(1, -4, 0, 14),
            LayoutOrder = consoleOrder,
            Parent = consoleScroll,
        })
        consoleShown = consoleShown + 1
        consoleLines[#consoleLines + 1] = row
        if #consoleLines > CONSOLE_LIMIT then
            local oldest = table.remove(consoleLines, 1)
            if oldest then
                oldest:Destroy()
                consoleShown = consoleShown - 1
            end
        end
        consoleCount.Text = tostring(consoleShown) .. (#consoleLines == 1 and " line" or " lines")
        -- Follow the tail unless the user has scrolled up to read history.
        local atBottom = consoleScroll.CanvasPosition.Y + consoleScroll.AbsoluteSize.Y
            >= consoleScroll.AbsoluteSize.Y + 8
        task.defer(function()
            if not unloaded and atBottom then
                consoleScroll.CanvasPosition = Vector2.new(0, consoleScroll.AbsoluteCanvasSize.Y)
            end
        end)
    end
    consoleClear = function()
        for _, row in ipairs(consoleLines) do
            row:Destroy()
        end
        consoleLines = {}
        consoleShown = 0
        consoleOrder = 0
        consoleCount.Text = "0 lines"
        if consoleEmpty then
            consoleEmpty.Visible = true
        end
    end
    local function isFolderPath(path)
        path = NS.editorNormalizePath(path)
        if path == "" then
            return false
        end
        if type(isfolder) == "function" then
            local ok, value = pcall(isfolder, path)
            return ok and value == true
        end
        if type(isfile) == "function" then
            local ok, value = pcall(isfile, path)
            if ok and value == true then
                return false
            end
        end
        if type(listfiles) == "function" then
            local listed, items = pcall(listfiles, path)
            if listed and type(items) == "table" then
                if #items > 0 then
                    return true
                end
                if type(readfile) == "function" then
                    local readOk, contents = pcall(readfile, path)
                    if readOk and type(contents) == "string" then
                        return false
                    end
                end
                return true
            end
        end
        if type(readfile) == "function" then
            local readOk, contents = pcall(readfile, path)
            if readOk and type(contents) == "string" then
                return false
            end
        end
        return false
    end
    local function isFilePath(path)
        path = NS.editorNormalizePath(path)
        if path == "" then
            return false
        end
        if type(isfile) == "function" then
            local ok, value = pcall(isfile, path)
            if ok then
                return value == true
            end
        end
        if type(readfile) == "function" then
            local ok, contents = pcall(readfile, path)
            return ok and type(contents) == "string"
        end
        return false
    end
    local function pathExists(path)
        return isFolderPath(path) or isFilePath(path)
    end
    -- listfiles is not consistent across executors: some return bare names, others
    -- (Xeno) return workspace-relative paths such as "./MAS_Code/sub/file.luau".
    -- Joining those blindly would produce MAS_Code/MAS_Code/... so prefer whichever
    -- candidate actually exists, then fall back to the joined path.
    local function editorListedPath(folder, raw)
        local name = tostring(raw)
        local direct = NS.editorNormalizePath(name)
        local joined = NS.editorJoinPath(folder, name)
        if direct == "" or direct == NS.editorNormalizePath(folder) then
            return nil
        end
        if direct == joined then
            return joined
        end
        if pathExists(joined) then
            return joined
        end
        if pathExists(direct) then
            return direct
        end
        return joined
    end
    -- Path of `path` underneath `folder`, tolerating executors that mix absolute
    -- and relative forms. Used to keep a recursive listfiles result to one level.
    local function editorRelativePath(folder, path)
        local base = NS.editorNormalizePath(folder)
        local full = NS.editorNormalizePath(path)
        if base == "" or full == "" then
            return nil
        end
        local prefix = base .. "/"
        if full:sub(1, #prefix) == prefix then
            return full:sub(#prefix + 1)
        end
        if base:sub(1, 1) ~= "/" and not base:match("^%a:/") then
            local marker = "/" .. base .. "/"
            local at = full:find(marker, 1, true)
            if at then
                return full:sub(at + #marker)
            end
        end
        return nil
    end
    local function ensureFolder(path)
        path = NS.editorNormalizePath(path)
        if path == "" or path == "/" or path:match("^%a:/$") then
            return true
        end
        if isFolderPath(path) then
            return true
        end
        if type(makefolder) ~= "function" then
            return false, "makefolder is unavailable in this executor"
        end
        local parent = NS.editorPathParent(path)
        if parent then
            local ok, err = ensureFolder(parent)
            if not ok then
                return false, err
            end
        end
        local ok, err = pcall(makefolder, path)
        if ok or isFolderPath(path) then
            return true
        end
        return false, tostring(err)
    end
    local function trim(value)
        return tostring(value or ""):gsub("^%s+", ""):gsub("%s+$", "")
    end
    local function isPathWithin(path, root)
        path = NS.editorNormalizePath(path)
        root = NS.editorNormalizePath(root)
        if root == "" then
            return path == ""
        end
        local prefix = root:sub(-1) == "/" and root or (root .. "/")
        return path == root or path:sub(1, #prefix) == prefix
    end
    local function nextUntitledPath()
        local index = 1
        while index < 1000 do
            local name = index == 1 and "untitled.luau" or ("untitled_" .. index .. ".luau")
            local path = NS.editorJoinPath(currentFolder, name)
            if not pathExists(path) and not buffers[path] then
                return path
            end
            index += 1
        end
        return NS.editorJoinPath(currentFolder, "untitled_" .. tostring(os.time()) .. ".luau")
    end
    local function rebasePath(path, oldPath, newPath)
        if not path then
            return nil
        end
        if path == oldPath then
            return newPath
        end
        local prefix = oldPath .. "/"
        if path:sub(1, #prefix) == prefix then
            return newPath .. path:sub(#prefix)
        end
        return path
    end
    updateEditorPaths = function(oldPath, newPath)
        local nextBuffers = {}
        local nextOrder = {}
        for _, path in ipairs(bufferOrder) do
            local target = rebasePath(path, oldPath, newPath)
            local buffer = buffers[path]
            if buffer and target then
                nextBuffers[target] = buffer
                table.insert(nextOrder, target)
            end
        end
        buffers = nextBuffers
        bufferOrder = nextOrder
        activePath = rebasePath(activePath, oldPath, newPath)
        selectedPath = rebasePath(selectedPath, oldPath, newPath)
        currentFolder = rebasePath(currentFolder, oldPath, newPath)
    end
    local function resetEditor()
        activePath = nil
        loadingEditor = true
        editor.Text = ""
        editor.CursorPosition = 1
        loadingEditor = false
        editor.TextEditable = false
        editorScroll.CanvasPosition = Vector2.new(0, 0)
        updateEditorLayout()
        scheduleHighlight(true)
        updateChrome()
        refreshTabs()
    end
    refreshTabs = function()
        for _, child in ipairs(tabsScroll:GetChildren()) do
            if child:IsA("Frame") and child.Name == "EditorTabRow" then
                child:Destroy()
            end
        end
        -- Fixed Info tab first, before the open files.
        do
            local row = make("Frame", {
                Name = "EditorTabRow",
                Size = UDim2.new(0, 88, 1, 0),
                BackgroundColor3 = editorInfoShown and PANEL_SOFT or PANEL_BG,
                BorderSizePixel = 0,
                LayoutOrder = 0,
                Parent = tabsScroll,
            })
            row.ClipsDescendants = true
            make("Frame", {
                Size = UDim2.new(0, 1, 1, 0),
                Position = UDim2.new(1, -1, 0, 0),
                BackgroundColor3 = BORDER,
                BackgroundTransparency = 0.55,
                BorderSizePixel = 0,
                Parent = row,
            })
            if editorInfoShown then
                make("Frame", {
                    Size = UDim2.new(1, 0, 0, 2),
                    Position = UDim2.new(0, 0, 1, -2),
                    BackgroundColor3 = ACCENT,
                    BorderSizePixel = 0,
                    Parent = row,
                })
            end
            local hit = make("TextButton", {
                Text = "  Info",
                AutoButtonColor = false,
                BackgroundTransparency = 1,
                BorderSizePixel = 0,
                Font = editorInfoShown and UI_FONT_BOLD or UI_FONT,
                TextSize = 10,
                TextColor3 = editorInfoShown and TEXT or MUTED,
                TextXAlignment = Enum.TextXAlignment.Left,
                Size = UDim2.new(1, 0, 1, 0),
                Parent = row,
            })
            hit.Activated:Connect(function()
                showEditorInfo(true)
            end)
            hit.MouseEnter:Connect(function()
                if not editorInfoShown then
                    row.BackgroundColor3 = ELEMENT
                end
            end)
            hit.MouseLeave:Connect(function()
                if not editorInfoShown then
                    row.BackgroundColor3 = PANEL_BG
                end
            end)
        end
        local activeIndex = nil
        for index, path in ipairs(bufferOrder) do
            local tabPath = path
            local buffer = buffers[tabPath]
            if buffer then
                local active = tabPath == activePath and not editorInfoShown
                if active then
                    activeIndex = index
                end
                local row = make("Frame", {
                    Name = "EditorTabRow",
                    Size = UDim2.new(0, 138, 1, 0),
                    BackgroundColor3 = active and PANEL_SOFT or PANEL_BG,
                    BorderSizePixel = 0,
                    LayoutOrder = index,
                    Parent = tabsScroll,
                })
                row.ClipsDescendants = true
                make("Frame", {
                    Size = UDim2.new(0, 1, 1, 0),
                    Position = UDim2.new(1, -1, 0, 0),
                    BackgroundColor3 = BORDER,
                    BackgroundTransparency = 0.55,
                    BorderSizePixel = 0,
                    Parent = row,
                })
                if active then
                    make("Frame", {
                        Size = UDim2.new(1, 0, 0, 2),
                        Position = UDim2.new(0, 0, 1, -2),
                        BackgroundColor3 = ACCENT,
                        BorderSizePixel = 0,
                        Parent = row,
                    })
                end
                local label = NS.editorPathBase(tabPath)
                if buffer.dirty then
                    label = label .. "  •"
                end
                local hit = make("TextButton", {
                    Text = "  " .. label,
                    AutoButtonColor = false,
                    BackgroundTransparency = 1,
                    BorderSizePixel = 0,
                    Font = active and UI_FONT_BOLD or UI_FONT,
                    TextSize = 10,
                    TextColor3 = active and TEXT or MUTED,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                    Size = UDim2.new(1, -22, 1, 0),
                    Parent = row,
                })
                hit.Activated:Connect(function()
                    showBuffer(tabPath)
                end)
                hit.MouseEnter:Connect(function()
                    if not active then
                        row.BackgroundColor3 = ELEMENT
                    end
                end)
                hit.MouseLeave:Connect(function()
                    if not active then
                        row.BackgroundColor3 = PANEL_BG
                    end
                end)
                local close = make("TextButton", {
                    Text = "×",
                    AutoButtonColor = false,
                    BackgroundTransparency = 1,
                    BorderSizePixel = 0,
                    Font = UI_FONT,
                    TextSize = 12,
                    TextColor3 = FAINT,
                    Position = UDim2.new(1, -22, 0, 0),
                    Size = UDim2.new(0, 20, 1, 0),
                    Parent = row,
                })
                close.MouseEnter:Connect(function()
                    close.TextColor3 = ERROR_COLOR
                end)
                close.MouseLeave:Connect(function()
                    close.TextColor3 = FAINT
                end)
                close.Activated:Connect(function()
                    closeBuffer(tabPath)
                end)
            end
        end
        if activeIndex then
            local targetX = math.max(0, (activeIndex - 1) * 138 - 24)
            tabsScroll.CanvasPosition = Vector2.new(targetX, 0)
        end
    end
    setStatus = function(message, isError)
        statusRight.Text = tostring(message or "")
        statusRight.TextColor3 = isError and ERROR_COLOR or MUTED
        local deadline = os.clock() + 6
        statusMessageUntil = deadline
        task.delay(6, function()
            if not unloaded and statusMessageUntil == deadline then
                statusMessageUntil = 0
                updateChrome()
            end
        end)
    end
    ----------------------------------------------------------------
    -- Caret and selection
    -- The TextBox paints no glyphs, so it also draws no caret and no
    -- selection highlight. Both are rebuilt here from CursorPosition and
    -- SelectionStart with the same monospace metrics as the colour layer.
    ----------------------------------------------------------------
    local TEXT_SERVICE = game:GetService("TextService")
    local MEASURE_BOUNDS = Vector2.new(100000, 100000)
    local selectionFrames = {}
    local caretBlinkAt = 0
    local caretShown = false
    -- The engine resets CursorPosition and SelectionStart to -1 as soon as the
    -- box loses focus, which happens the moment you click a toolbar button. Keep
    -- the last real values so Exec still sees what was selected a second ago.
    local lastCursor = 1
    local lastSelection = 1
    -- Font.Code is strictly monospace at EditorTheme.CodeTextSize: a 64-glyph
    -- probe gives the exact per-character advance, so widths cost one multiply
    -- instead of a TextService call per line.
    local CHAR_ADVANCE = 0
    do
        local ok, size = pcall(TEXT_SERVICE.GetTextSize, TEXT_SERVICE, string.rep("M", 64), EditorTheme.CodeTextSize, CODE_FONT, MEASURE_BOUNDS)
        if ok and size and size.X and size.X > 0 then
            CHAR_ADVANCE = size.X / 64
        end
        if CHAR_ADVANCE <= 0 then
            CHAR_ADVANCE = 6.875
        end
    end
    local function textWidth(value)
        if not value or value == "" then
            return 0
        end
        return #value * CHAR_ADVANCE
    end
    -- Line-start index shared by caret, selection, status bar, completion and
    -- the mouse mapper. Built once per text change, then binary searched.
    local lineIndex = (function()
        local cachedText = nil
        local starts = { 1 }
        local function ensure()
            local text = editor.Text or ""
            if cachedText ~= text then
                cachedText = text
                starts = { 1 }
                local from = 1
                while true do
                    local newline = string.find(text, "\n", from, true)
                    if not newline then
                        break
                    end
                    starts[#starts + 1] = newline + 1
                    from = newline + 1
                end
            end
            return starts
        end
        local function locate(position)
            local edges = ensure()
            local text = cachedText or ""
            position = math.clamp(position or 1, 1, #text + 1)
            local lo, hi = 1, #edges
            while lo < hi do
                local mid = math.floor((lo + hi + 1) / 2)
                if edges[mid] <= position then
                    lo = mid
                else
                    hi = mid - 1
                end
            end
            local lineStart = edges[lo]
            local lineEnd = (edges[lo + 1] and (edges[lo + 1] - 2)) or #text
            return lo - 1, position - lineStart, lineStart, lineEnd
        end
        return { ensure = ensure, locate = locate }
    end)()
    updateCaret = function()
        if unloaded or not editor or not caret then
            return
        end
        local focused = false
        pcall(function()
            focused = editor:IsFocused()
        end)
        if not focused then
            caret.Visible = false
            caretShown = false
            if EditorTab._currentLine then
                EditorTab._currentLine.Visible = false
            end
            return
        end
        local text = editor.Text or ""
        local livePosition = editor.CursorPosition or -1
        if livePosition >= 1 then
            lastCursor = livePosition
        end
        local position = math.clamp(livePosition >= 1 and livePosition or lastCursor, 1, #text + 1)
        local row, column, lineStart = lineIndex.locate(position)
        -- Measure the real width of the text before the caret on this line with
        -- TextService instead of multiplying a fixed per-glyph advance: the fixed
        -- advance drifts as the line grows because it is only an approximation.
        local prefix = string.sub(text, lineStart, position - 1)
        local prefixWidth = 0
        local okSize, size = pcall(TEXT_SERVICE.GetTextSize, TEXT_SERVICE, prefix, EditorTheme.CodeTextSize, CODE_FONT, MEASURE_BOUNDS)
        if okSize and size and type(size.X) == "number" then
            prefixWidth = size.X
        else
            prefixWidth = column * CHAR_ADVANCE
        end
        caret.Position = UDim2.new(0, 50 + prefixWidth, 0, 8 + row * LINE_HEIGHT)
        caret.Size = UDim2.new(0, 2, 0, LINE_HEIGHT)
        caret.Visible = true
        local band = EditorTab._currentLine
        if band then
            band.Position = UDim2.new(0, 50, 0, 8 + row * LINE_HEIGHT)
            band.Size = UDim2.new(1, -50, 0, LINE_HEIGHT)
            band.Visible = true
        end
        caretShown = true
        caretBlinkAt = os.clock() + 0.5
    end
    updateSelection = function()
        if unloaded or not editor or not selectionLayer then
            return
        end
        local text = editor.Text or ""
        local total = #text
        local rawCursor = editor.CursorPosition or -1
        local rawAnchor = editor.SelectionStart or -1
        if rawCursor >= 1 then
            lastCursor = rawCursor
        end
        if rawAnchor >= 1 then
            lastSelection = rawAnchor
        end
        -- The bands follow the live values only: an unfocused box has no
        -- selection, and painting the remembered one would show a highlight the
        -- user never made. The memory is only consulted by Exec.
        local cursor = math.clamp(rawCursor >= 1 and rawCursor or 1, 1, total + 1)
        local anchor = math.clamp(rawAnchor >= 1 and rawAnchor or cursor, 1, total + 1)
        local from = math.min(anchor, cursor)
        local to = math.max(anchor, cursor)
        local used = 0
        local scrollY = editorScroll.CanvasPosition.Y
        local viewport = editorScroll.AbsoluteSize.Y
        if viewport < 40 then
            viewport = 320
        end
        local firstRow = math.floor(scrollY / LINE_HEIGHT) - 1
        local lastRow = math.ceil((scrollY + viewport) / LINE_HEIGHT) + 1
        if to > from then
            local fromRow = lineIndex.locate(from)
            local toRow = lineIndex.locate(to)
            if toRow >= firstRow and fromRow <= lastRow then
                local edges = lineIndex.ensure()
                local startRow = math.max(fromRow, firstRow)
                local endRow = math.min(toRow, lastRow)
                for row = startRow, endRow do
                    local lineStart = edges[row + 1]
                    local lineEnd = (edges[row + 2] and (edges[row + 2] - 2)) or total
                    local selFrom = from > lineStart and from or lineStart
                    local continues = (to - 1) > lineEnd
                    local selTo = continues and (lineEnd + 1) or math.min(to, lineEnd + 1)
                    if selTo > selFrom then
                        local x1 = (selFrom - lineStart) * CHAR_ADVANCE
                        local x2 = (math.min(selTo, lineEnd + 1) - lineStart) * CHAR_ADVANCE
                        if continues then
                            x2 = x2 + 6
                        end
                        -- A selected empty row still needs a visible block, the way a
                        -- native selection shows a sliver on blank lines.
                        if x2 <= x1 then
                            x2 = x1 + 6
                        end
                        if x2 > x1 then
                            used = used + 1
                            local frame = selectionFrames[used]
                            if not frame then
                                frame = Instance.new("Frame")
                                frame.BackgroundColor3 = SELECTION_COLOR
                                frame.BackgroundTransparency = SELECTION_TRANSPARENCY
                                frame.BorderSizePixel = 0
                                frame.ZIndex = 5
                                frame.Parent = selectionLayer
                                selectionFrames[used] = frame
                            end
                            -- selectionLayer already sits on the text origin, so the
                            -- rect offsets are relative to it, not to the pane.
                            frame.Position = UDim2.new(0, x1, 0, row * LINE_HEIGHT)
                            frame.Size = UDim2.new(0, x2 - x1, 0, LINE_HEIGHT)
                            frame.Visible = true
                        end
                    end
                end
            end
        end
        for index = used + 1, #selectionFrames do
            selectionFrames[index].Visible = false
        end
    end
    ----------------------------------------------------------------
    -- Mouse selection
    -- A TextBox lays out only its first 16,384 glyphs for pointer
    -- hit-testing, so the engine snaps clicks and drags past roughly the
    -- first 400 lines back near the top. Map the pointer to a byte offset
    -- here and set SelectionStart/CursorPosition directly instead.
    ----------------------------------------------------------------
    local mouseSelection = (function()
        local UIS = game:GetService("UserInputService")
        local GuiService = game:GetService("GuiService")
        local RunService = game:GetService("RunService")
        -- AbsolutePosition sits inside the GUI inset while pointer positions
        -- include it, so add the inset to every AbsolutePosition used below.
        -- AbsolutePosition sits inside the GUI inset while GetMouseLocation
        -- includes it. InputObject.Position (mouse down, touch) uses the same
        -- space as AbsolutePosition, so add the inset to it before mapping.
        local insetX, insetY = 0, 0
        pcall(function()
            local topInset = GuiService:GetGuiInset()
            if topInset then
                insetX = topInset.X or 0
                insetY = topInset.Y or 0
            end
        end)
        local active = false
        local dragging = false
        local touch = false
        local touchPointer = Vector2.new(0, 0)
        local anchor = 1
        local applied = -1
        local lastClickAt = 0
        local lastClickOffset = -1
        local restoreAnchor = 1
        local restoreCursor = 1
        local restoreFrames = 0
        local function offsetAt(x, y)
            local text = editor.Text or ""
            local edges = lineIndex.ensure()
            local origin = editor.AbsolutePosition
            local row = math.floor((y - (origin.Y + insetY)) / LINE_HEIGHT)
            if row < 0 then
                row = 0
            elseif row > #edges - 1 then
                row = #edges - 1
            end
            local lineStart = edges[row + 1]
            local lineEnd = (edges[row + 2] and edges[row + 2] - 2) or #text
            local lineLength = math.max(0, lineEnd - lineStart + 1)
            local column = math.floor((x - origin.X) / CHAR_ADVANCE + 0.5)
            if column < 0 then
                column = 0
            elseif column > lineLength then
                column = lineLength
            end
            return lineStart + column
        end
        local function isWordByte(byte)
            return byte ~= nil and ((byte >= 48 and byte <= 57) or (byte >= 65 and byte <= 90) or (byte >= 97 and byte <= 122) or byte == 95)
        end
        local function wordRange(offset)
            local text = editor.Text or ""
            local first = offset
            if not isWordByte(string.byte(text, first)) and isWordByte(string.byte(text, first - 1)) then
                first = first - 1
            end
            if not isWordByte(string.byte(text, first)) then
                return offset, offset
            end
            local wordStart = first
            while wordStart > 1 and isWordByte(string.byte(text, wordStart - 1)) do
                wordStart = wordStart - 1
            end
            local wordEnd = first
            while wordEnd <= #text and isWordByte(string.byte(text, wordEnd)) do
                wordEnd = wordEnd + 1
            end
            return wordStart, wordEnd
        end
        local function paint(from, to)
            local total = #(editor.Text or "")
            from = math.clamp(from, 1, total + 1)
            to = math.clamp(to, 1, total + 1)
            if editor.SelectionStart ~= from then
                editor.SelectionStart = from
            end
            if editor.CursorPosition ~= to then
                editor.CursorPosition = to
            end
            lastSelection = from
            lastCursor = to
        end
        local function pointerNow()
            if not touch then
                local mouse = UIS:GetMouseLocation()
                return mouse.X, mouse.Y
            end
            return touchPointer.X, touchPointer.Y
        end
        local function step()
            if not active or not dragging then
                return
            end
            local x, y = pointerNow()
            local scrollTop = editorScroll.AbsolutePosition.Y + insetY
            local scrollBottom = scrollTop + editorScroll.AbsoluteSize.Y
            local delta = 0
            if y < scrollTop + 6 then
                delta = -math.clamp((scrollTop + 6 - y) * 0.35, 4, 36)
            elseif y > scrollBottom - 6 then
                delta = math.clamp((y - (scrollBottom - 6)) * 0.35, 4, 36)
            end
            if delta ~= 0 then
                local maxScroll = math.max(0, editorScroll.CanvasSize.Y.Offset - editorScroll.AbsoluteSize.Y)
                local nextY = math.clamp(editorScroll.CanvasPosition.Y + delta, 0, maxScroll)
                if nextY ~= editorScroll.CanvasPosition.Y then
                    editorScroll.CanvasPosition = Vector2.new(0, nextY)
                end
            end
            local offset = offsetAt(x, y)
            if offset ~= applied or editor.SelectionStart ~= anchor or editor.CursorPosition ~= offset then
                applied = offset
                paint(anchor, offset)
            end
        end
        local function finish()
            if not active then
                return
            end
            local x, y = pointerNow()
            local wasDragging = dragging
            active = false
            dragging = false
            touch = false
            local cursor = applied
            if wasDragging then
                cursor = offsetAt(x, y)
                applied = cursor
            end
            paint(anchor, cursor)
            -- The engine also handled this gesture with its 16,384-glyph limit;
            -- put our offsets back for a couple of frames after it lets go.
            restoreAnchor = anchor
            restoreCursor = cursor
            restoreFrames = 2
        end
        track(RunService.RenderStepped:Connect(function()
            if unloaded then
                return
            end
            if active and dragging then
                step()
            elseif restoreFrames > 0 then
                restoreFrames = restoreFrames - 1
                if editor.SelectionStart ~= restoreAnchor or editor.CursorPosition ~= restoreCursor then
                    paint(restoreAnchor, restoreCursor)
                end
            end
        end))
        track(editor.InputBegan:Connect(function(input)
            if unloaded then
                return
            end
            local kind = input.UserInputType
            if kind ~= Enum.UserInputType.MouseButton1 and kind ~= Enum.UserInputType.Touch then
                return
            end
            if not editor.TextEditable then
                return
            end
            local now = os.clock()
            touch = (kind == Enum.UserInputType.Touch)
            local pointerX = input.Position.X + insetX
            local pointerY = input.Position.Y + insetY
            touchPointer = Vector2.new(pointerX, pointerY)
            local previousAnchor = editor.SelectionStart or -1
            local offset = offsetAt(pointerX, pointerY)
            local shift = false
            if not touch then
                shift = UIS:IsKeyDown(Enum.KeyCode.LeftShift) or UIS:IsKeyDown(Enum.KeyCode.RightShift)
            end
            task.defer(function()
                if unloaded or not editor or not editor.Parent then
                    return
                end
                pcall(function()
                    editor:CaptureFocus()
                end)
                if completion then
                    completion.disarm()
                end
                local doubleClick = (not touch) and (now - lastClickAt <= 0.35) and math.abs(offset - lastClickOffset) <= 2
                if doubleClick then
                    lastClickAt = 0
                    local wordStart, wordEnd = wordRange(offset)
                    anchor = wordStart
                    applied = wordEnd
                    active = true
                    dragging = false
                    restoreFrames = 0
                    paint(wordStart, wordEnd)
                    return
                end
                lastClickAt = now
                lastClickOffset = offset
                active = true
                dragging = true
                if shift and previousAnchor >= 1 then
                    anchor = previousAnchor
                else
                    anchor = offset
                end
                applied = offset
                restoreFrames = 0
                paint(anchor, offset)
            end)
        end))
        track(UIS.InputEnded:Connect(function(input)
            if not active then
                return
            end
            local kind = input.UserInputType
            if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
                finish()
            end
        end))
        track(UIS.InputChanged:Connect(function(input)
            if not active or not touch then
                return
            end
            if input.UserInputType == Enum.UserInputType.Touch then
                touchPointer = Vector2.new(input.Position.X + insetX, input.Position.Y + insetY)
            end
        end))
    end)()
    ----------------------------------------------------------------
    -- Editor autocomplete
    ----------------------------------------------------------------
    -- Keyword, global and member suggestions under the caret.
    -- Tab and Enter accept, Up and Down cycle, Escape hides.
    -- One IIFE so setupEditorTab keeps its registers.
    ----------------------------------------------------------------
    completion = (function()
        local armed = false
        local popup = nil
        local popupRows = {}
        local popupLabels = {}
        local matches = {}
        local matchIndex = 1
        local hoverIndex = 0
        local hovering = false
        local lastContext = nil
        local busy = false
        local MAX_ROWS = 8
        local ROW_HEIGHT = 18
        local POPUP_WIDTH = 230
        -- Black-neon style: near-black panel, neon green glow, black text on neon.
        local NEON_BG = Color3.fromRGB(5, 7, 6)
        local NEON_ROW = Color3.fromRGB(9, 13, 11)
        local NEON_LINE = Color3.fromRGB(57, 255, 136)
        local NEON_TEXT = Color3.fromRGB(196, 255, 220)
        local NEON_ON = Color3.fromRGB(2, 8, 4)
        local neonStroke = nil
        local UserInputService = game:GetService("UserInputService")
        local function isIdentByte(byte)
            return byte ~= nil and ((byte >= 48 and byte <= 57) or (byte >= 65 and byte <= 90) or (byte >= 97 and byte <= 122) or byte == 95)
        end
        local function isIdentCharAt(text, index)
            return isIdentByte(string.byte(text, index))
        end
        local function hidePopup()
            if popup then
                popup.Visible = false
            end
            for index = 1, #popupRows do
                popupRows[index].Visible = false
            end
        end
        local function lineIsCode(text, position)
            local _, _, lineStart, lineEnd = lineIndex.locate(position)
            local fullLine = string.sub(text, lineStart, lineEnd)
            if fullLine:match("^%s*%-%-") then
                return false
            end
            local quotes = 0
            local index = 1
            while index <= #fullLine do
                local byte = string.byte(fullLine, index)
                if byte == 34 or byte == 39 then
                    quotes = quotes + 1
                elseif byte == 92 then
                    index = index + 1
                end
                index = index + 1
            end
            if quotes % 2 == 1 then
                return false
            end
            return true
        end
        local function getContext()
            if not editor then
                return nil
            end
            local text = editor.Text or ""
            local position = editor.CursorPosition or -1
            if position < 1 then
                position = lastCursor
            end
            if position < 1 then
                return nil
            end
            position = math.min(position, #text + 1)
            local selectionStart = editor.SelectionStart or -1
            if selectionStart >= 1 and selectionStart ~= position then
                return nil
            end
            local wordStart = position
            local memberMode = false
            local owner = nil
            if position > 1 and isIdentCharAt(text, position - 1) then
                wordStart = position - 1
                while wordStart > 1 and isIdentCharAt(text, wordStart - 1) do
                    wordStart = wordStart - 1
                end
            else
                if position > 1 and string.byte(text, position - 1) == 46 then
                    local ownerEnd = position - 2
                    local ownerStart = ownerEnd
                    while ownerStart >= 1 and isIdentCharAt(text, ownerStart) do
                        ownerStart = ownerStart - 1
                    end
                    if ownerStart < ownerEnd then
                        owner = text:sub(ownerStart + 1, ownerEnd)
                        memberMode = true
                    end
                end
                if not memberMode then
                    return nil
                end
            end
            if not lineIsCode(text, position) then
                return nil
            end
            local word = text:sub(wordStart, position - 1)
            return {
                text = text,
                position = position,
                word = word,
                wordStart = wordStart,
                memberMode = memberMode,
                owner = owner,
            }
        end
        local wordList = nil
        local function sortedWordList()
            if wordList then
                return wordList
            end
            local seen = {}
            local list = {}
            for label in pairs(SYN_GLOBALS) do
                if not seen[label] then
                    seen[label] = true
                    list[#list + 1] = { label = label, tag = "built-in" }
                end
            end
            for label in pairs(SYN_KEYWORDS) do
                if not seen[label] then
                    seen[label] = true
                    list[#list + 1] = { label = label, tag = "built-in" }
                end
            end
            for label in pairs(SYN_TYPES) do
                if not seen[label] then
                    seen[label] = true
                    list[#list + 1] = { label = label, tag = "built-in" }
                end
            end
            for _, extra in ipairs({ "package", "_G", "_VERSION" }) do
                if not seen[extra] then
                    seen[extra] = true
                    list[#list + 1] = { label = extra, tag = "built-in" }
                end
            end
            -- MAS script APIs, the same names the Info tab lists.
            for _, extra in ipairs({
                "MAS_CodeInterpreter_Unload", "MAS_StopClientReading", "MAS_LogicGraphStops", "MAS_Hud", "MAS_RichText", "MASCodeEditor",
                "LocalRequire", "ExecuteCommand", "masInterpreter",
                "getRank", "getRankJson", "isRanked", "isAdmin", "isMAS", "getVersion", "getJoinCode",
                "getPlaceInfo", "getPlaceInfoJson", "getPlayers", "getPlayersJson", "getPresence", "getPresenceJson",
                "onJoin", "onJoinJson", "onLeave", "onLeaveJson", "onSpawn", "onSpawnJson", "onDeath", "onDeathJson",
                "onChat", "onChatJson", "onTouch", "onTouchJson", "onPrompt", "onPromptJson",
            }) do
                if not seen[extra] then
                    seen[extra] = true
                    list[#list + 1] = { label = extra, tag = "MAS" }
                end
            end
            table.sort(list, function(a, b)
                return a.label < b.label
            end)
            wordList = list
            return list
        end
        local function resolveOwner(owner)
            if type(owner) ~= "string" then
                return nil
            end
            local ok, env = pcall(function()
                return getgenv()
            end)
            if not ok or type(env) ~= "table" then
                return nil
            end
            local okTable, tableObj = pcall(function()
                return env[owner]
            end)
            if okTable and type(tableObj) == "table" then
                return tableObj
            end
            return nil
        end
        local function buildMatches(context)
            local list = {}
            local seen = {}
            if context.memberMode then
                local tableObj = resolveOwner(context.owner)
                if type(tableObj) == "table" then
                    for label in pairs(tableObj) do
                        if type(label) == "string" and not seen[label] then
                            seen[label] = true
                            list[#list + 1] = { label = label, tag = nil }
                        end
                    end
                    table.sort(list, function(a, b)
                        return a.label < b.label
                    end)
                end
            else
                local prefix = context.word:lower()
                for _, item in ipairs(sortedWordList()) do
                    if item.label:lower():sub(1, #prefix) == prefix and item.label:lower() ~= prefix and not seen[item.label] then
                        seen[item.label] = true
                        list[#list + 1] = { label = item.label, tag = item.tag }
                    end
                end
            end
            return list
        end
        local function acceptMatch(index, baseContext)
            local match = matches[index]
            if not match then
                return
            end
            local context = baseContext or getContext()
            if not context then
                return
            end
            busy = true
            local text = context.text
            local position = context.position
            local newText
            local newCursor
            if context.memberMode then
                newText = text:sub(1, position - 1) .. match.label .. text:sub(position)
                newCursor = position + #match.label
            else
                newText = text:sub(1, context.wordStart - 1) .. match.label .. text:sub(position)
                newCursor = context.wordStart + #match.label
            end
            editor.Text = newText
            editor.CursorPosition = newCursor
            editor.SelectionStart = newCursor
            task.defer(function()
                local current = editor.Text or ""
                if current ~= newText then
                    local prefix = string.sub(newText, 1, newCursor - 1)
                    local suffix = string.sub(newText, newCursor)
                    if current == prefix .. "\t" .. suffix
                        or current == prefix .. "\n" .. suffix
                        or current == prefix .. "\r" .. suffix then
                        editor.Text = newText
                        editor.CursorPosition = newCursor
                        editor.SelectionStart = newCursor
                    end
                end
            end)
            hidePopup()
            busy = false
        end
        local function ensurePopup()
            if popup then
                return
            end
            popup = make("Frame", {
                Name = "EditorCompletionPopup",
                BackgroundColor3 = NEON_BG,
                BorderSizePixel = 0,
                Size = UDim2.new(0, POPUP_WIDTH, 0, 0),
                Position = UDim2.new(0, 50, 0, 8),
                ClipsDescendants = true,
                ZIndex = 30,
                Parent = editorPane,
            })
            rounded(popup, 6)
            neonStroke = outline(popup, ACCENT, 0.05)
            neonStroke.Thickness = 1.5
            popupRows = {}
            popupLabels = {}
            for index = 1, MAX_ROWS do
                local row = make("TextButton", {
                    Name = "EditorCompletionRow" .. index,
                    Text = "",
                    AutoButtonColor = false,
                    Size = UDim2.new(1, 0, 0, ROW_HEIGHT),
                    Position = UDim2.new(0, 0, 0, (index - 1) * ROW_HEIGHT),
                    BorderSizePixel = 0,
                    ClipsDescendants = true,
                    ZIndex = 31,
                    Active = true,
                    BackgroundColor3 = NEON_ROW,
                    Parent = popup,
                })
                local label = make("TextLabel", {
                    Text = "",
                    BackgroundTransparency = 1,
                    Font = UI_FONT,
                    TextSize = 12,
                    TextColor3 = NEON_TEXT,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    TextYAlignment = Enum.TextYAlignment.Center,
                    Position = UDim2.new(0, 6, 0, 0),
                    Size = UDim2.new(1, -12, 1, 0),
                    Parent = row,
                })
                track(row.MouseEnter:Connect(function()
                    hoverIndex = index
                    matchIndex = index
                    for otherIndex = 1, #popupRows do
                        local other = popupRows[otherIndex]
                        if other then
                            local selected = otherIndex == index
                            other.BackgroundColor3 = selected and NEON_ON or NEON_ROW
                            local otherLabel = popupLabels[otherIndex]
                            if otherLabel then
                                otherLabel.TextColor3 = selected and NEON_LINE or NEON_TEXT
                            end
                        end
                    end
                end))
                track(row.MouseLeave:Connect(function()
                    hoverIndex = 0
                end))
                track(row.Activated:Connect(function()
                    acceptMatch(index)
                end))
                popupRows[index] = row
                popupLabels[index] = label
            end
            track(popup.MouseEnter:Connect(function()
                hovering = true
            end))
            track(popup.MouseLeave:Connect(function()
                hovering = false
            end))
        end
        local function positionPopup(context)
            if not popup then
                return
            end
            context = context or getContext()
            if not context then
                return
            end
            local row, column = lineIndex.locate(context.position)
            local x = 50 + column * CHAR_ADVANCE
            local paneWidth = editorPane.AbsoluteSize.X or 0
            if paneWidth > POPUP_WIDTH then
                x = math.clamp(x, 0, paneWidth - POPUP_WIDTH)
            end
            local y = 8 + (row + 1) * LINE_HEIGHT - (editorScroll.CanvasPosition.Y or 0)
            local paneHeight = editorPane.AbsoluteSize.Y or 0
            local popupHeight = popup.Size.Y.Offset or 0
            if paneHeight > 0 and popupHeight > 0 and y + popupHeight > paneHeight then
                y = paneHeight - popupHeight
            end
            if y < 0 then
                y = 0
            end
            if popup.Position.X.Offset ~= x or popup.Position.Y.Offset ~= y then
                popup.Position = UDim2.new(0, x, 0, y)
            end
        end
        local function render(context)
            local visibleCount = math.min(#matches, MAX_ROWS)
            ensurePopup()
            popup.Visible = true
            for index = 1, #popupRows do
                popupRows[index].Visible = false
            end
            for index = 1, visibleCount do
                local row = popupRows[index]
                if row then
                    row.Visible = true
                    local label = popupLabels[index]
                    if label and matches[index] then
                        label.Text = matches[index].label
                        if matches[index].tag then
                            label.Text = matches[index].label .. "  " .. matches[index].tag
                        end
                    end
                    if index == matchIndex then
                        row.BackgroundColor3 = NEON_ON
                        if label then
                            label.TextColor3 = NEON_LINE
                        end
                    else
                        row.BackgroundColor3 = NEON_ROW
                        if label then
                            label.TextColor3 = NEON_TEXT
                        end
                    end
                    row.Position = UDim2.new(0, 0, 0, (index - 1) * ROW_HEIGHT)
                    row.Size = UDim2.new(1, 0, 0, ROW_HEIGHT)
                end
            end
            if neonStroke then
                neonStroke.Color = ACCENT
            end
            if popup then
                local height = visibleCount * ROW_HEIGHT
                if popup.Size.Y.Offset ~= height then
                    popup.Size = UDim2.new(0, POPUP_WIDTH, 0, height)
                end
                positionPopup(context)
            end
        end
        local function update()
            if busy then
                return
            end
            if not armed then
                if popup and popup.Visible then
                    hidePopup()
                end
                return
            end
            if popup and popup.Visible and lastContext and #matches > 0 then
                local liveText = editor and editor.Text or ""
                local livePosition = editor and editor.CursorPosition or -1
                if livePosition >= 2 and livePosition <= #liveText + 1 then
                    local inserted = liveText:sub(livePosition - 1, livePosition - 1)
                    if inserted == "\n" or inserted == "\t" then
                        local restored = liveText:sub(1, livePosition - 2) .. liveText:sub(livePosition)
                        if restored == lastContext.text then
                            acceptMatch(matchIndex, lastContext)
                            return
                        end
                    end
                end
            end
            if not editor then
                hidePopup()
                return
            end
            local context = getContext()
            if not context then
                hidePopup()
                return
            end
            local focused = false
            pcall(function()
                focused = editor:IsFocused()
            end)
            if not focused then
                hidePopup()
                return
            end
            if not (activePath and buffers[activePath]) then
                hidePopup()
                return
            end
            local sameQuery = lastContext ~= nil
                and lastContext.text == context.text
                and lastContext.word == context.word
                and lastContext.wordStart == context.wordStart
                and lastContext.memberMode == context.memberMode
                and lastContext.owner == context.owner
            if sameQuery then
                if #matches == 0 then
                    hidePopup()
                    return
                end
                if matchIndex > math.min(#matches, MAX_ROWS) then
                    matchIndex = 1
                end
                lastContext = context
                if popup and popup.Visible then
                    positionPopup(context)
                else
                    render(context)
                end
                return
            end
            matches = buildMatches(context)
            if #matches == 0 then
                hidePopup()
                return
            end
            matchIndex = 1
            lastContext = context
            render(context)
        end
        local function arm()
            armed = true
        end
        local function disarm()
            armed = false
            hidePopup()
        end
        track(UserInputService.InputBegan:Connect(function(input)
            if not popup or not popup.Visible or #matches == 0 then
                return
            end
            local focused = false
            pcall(function()
                focused = editor:IsFocused()
            end)
            if not focused then
                return
            end
            local key = input.KeyCode
            if key == Enum.KeyCode.Escape then
                hidePopup()
            elseif key == Enum.KeyCode.Up then
                local visibleCount = math.min(#matches, MAX_ROWS)
                if visibleCount > 0 then
                    if matchIndex > 1 then
                        matchIndex = matchIndex - 1
                    else
                        matchIndex = visibleCount
                    end
                    render(getContext())
                end
            elseif key == Enum.KeyCode.Down then
                local visibleCount = math.min(#matches, MAX_ROWS)
                if visibleCount > 0 then
                    if matchIndex < visibleCount then
                        matchIndex = matchIndex + 1
                    else
                        matchIndex = 1
                    end
                    render(getContext())
                end
            elseif key == Enum.KeyCode.Tab or key == Enum.KeyCode.Return or key == Enum.KeyCode.KeypadEnter then
                acceptMatch(matchIndex)
            end
        end))
        track(editor.FocusLost:Connect(function()
            if hovering and popup then
                task.defer(function()
                    if not hovering then
                        hidePopup()
                    end
                end, 0.4)
            else
                hidePopup()
            end
        end))
        return {
            update = update,
            arm = arm,
            disarm = disarm,
        }
    end)()
    ----------------------------------------------------------------
    -- Info tab: lists the globals and helpers a script can call.
    ----------------------------------------------------------------
    local infoPane = make("ScrollingFrame", {
        Name = "InfoPane",
        Position = UDim2.new(0, 184, 0, 0),
        Size = UDim2.new(1, -184, 1, 0),
        BackgroundColor3 = EDITOR_BG,
        BorderSizePixel = 0,
        CanvasSize = UDim2.new(),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        ScrollingDirection = Enum.ScrollingDirection.Y,
        ScrollBarThickness = 3,
        ScrollBarImageColor3 = BORDER,
        ScrollBarImageTransparency = 0.25,
        ClipsDescendants = true,
        Visible = false,
        ZIndex = 4,
        Parent = body,
    })
    rounded(infoPane, 5)
    outline(infoPane, BORDER, 0.55)
    make("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 4),
        Parent = infoPane,
    })
    make("UIPadding", {
        PaddingTop = UDim.new(0, 10),
        PaddingBottom = UDim.new(0, 14),
        PaddingLeft = UDim.new(0, 12),
        PaddingRight = UDim.new(0, 12),
        Parent = infoPane,
    })
    local infoOrder = 0
    local function infoText(text, size, color, bold)
        infoOrder = infoOrder + 1
        return make("TextLabel", {
            LayoutOrder = infoOrder,
            BackgroundTransparency = 1,
            Text = text,
            Font = bold and UI_FONT_BOLD or UI_FONT,
            TextSize = size or 12,
            TextColor3 = color or MUTED,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextWrapped = true,
            AutomaticSize = Enum.AutomaticSize.Y,
            Size = UDim2.new(1, 0, 0, 0),
            Parent = infoPane,
        })
    end
    local function infoExample(code)
        infoOrder = infoOrder + 1
        local toggle = make("TextButton", {
            LayoutOrder = infoOrder,
            BackgroundTransparency = 1,
            Text = "  Example code",
            Font = UI_FONT,
            TextSize = 11,
            TextColor3 = ACCENT,
            TextXAlignment = Enum.TextXAlignment.Left,
            Size = UDim2.new(1, 0, 0, 16),
            Parent = infoPane,
        })
        infoOrder = infoOrder + 1
        local block = make("TextLabel", {
            LayoutOrder = infoOrder,
            BackgroundColor3 = ELEMENT,
            BackgroundTransparency = 0.5,
            Text = code,
            Font = Enum.Font.Code,
            TextSize = 11,
            TextColor3 = TEXT,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextYAlignment = Enum.TextYAlignment.Top,
            TextWrapped = false,
            Size = UDim2.new(1, 0, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            Visible = false,
            Parent = infoPane,
        })
        make("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4), PaddingRight = UDim.new(0, 6), Parent = block })
        rounded(block, 4)
        toggle.Activated:Connect(function()
            block.Visible = not block.Visible
        end)
    end
    local function infoGroup(title, entries)
        infoText(title, 13, ACCENT, true)
        for _, entry in ipairs(entries) do
            infoText(entry[1], 12, TEXT, true)
            infoText(entry[2], 12, MUTED)
            if entry[3] then
                infoExample(entry[3])
            end
        end
    end
    infoText("MAS script APIs", 16, TEXT, true)
    infoText("Call these directly from Run or Exec scripts. They are plain globals while the interpreter is loaded: no setup step and no getgenv() needed.", 12, MUTED)
    infoOrder = infoOrder + 1
    local copyApiButton = make("TextButton", {
        LayoutOrder = infoOrder,
        BackgroundColor3 = ACCENT,
        BackgroundTransparency = 0.15,
        Text = "Copy API header",
        Font = UI_FONT_BOLD,
        TextSize = 12,
        TextColor3 = Color3.fromRGB(255, 255, 255),
        Size = UDim2.new(0, 140, 0, 24),
        Parent = infoPane,
    })
    rounded(copyApiButton, 4)
    copyApiButton.Activated:Connect(function()
        local header = "-- MAS Code Interpreter API header\n"
            .. "-- Globals: MAS_StopClientReading, MAS_Hud, MAS_RichText, MASCodeEditor, LocalRequire, ExecuteCommand\n"
            .. "-- Data: getRank, getRankJson, isRanked, isAdmin, isMAS, getVersion, getJoinCode, getPlaceInfo, getPlaceInfoJson, getPlayers, getPlayersJson, getPresence, getPresenceJson\n"
        if type(setclipboard) == "function" then
            setclipboard(header)
        else
            print(header)
        end
    end)
    infoGroup("Globals", {
        { "MAS_CodeInterpreter_Unload()", "Unloads the whole interpreter: window, labels, wires, graph copies, hooks and connections. Destroy GUI and the window x button call this." },
        { "MAS_StopClientReading()", "Stops every generated logic graph script started in this session. It disconnects their events and listeners and returns how many it stopped.", "print(MAS_StopClientReading())" },
        { "MAS_LogicGraphStops", "Table of stop functions for the generated graph scripts. Each generated script also returns its own stop function." },
        { "MAS_Hud", "Build info overlay table: parent, layer, beacons, targets, buildId, near and far colours." },
        { "MAS_RichText", "Rich Text tab data: PRESETS, COLORS, FONTS and TAGS tables." },
        { "MASCodeEditor", "Editor control table, always available. Fields: exec, run, refresh, setText, getText, select, focus, blur.", "MASCodeEditor.setText(\"print('hi')\")\nMASCodeEditor.run()" },
        { "LocalRequire(path)", "Loads a module from MAS_Code and returns it. \"./util\" resolves next to the running file, \"lib/util\" from the MAS_Code root. Results are cached. Installed while the interpreter is loaded.", "local util = LocalRequire(\"./util\")\nprint(util.foo())" },
        { "ExecuteCommand(command)", "Sends an HD Admin command through RequestCommand and adds ; when it is missing. Returns ok and a message. Works in Editor Run and Exec chunks when you have a rank.", "local ok, msg = ExecuteCommand(\"speed me 50\")\nprint(ok, msg)" },
    })
    infoGroup("Data collectors", {
        { "getRank(playerName)", "Reads HD Admin RetrieveServerRanks and returns a table for that player: name, displayName, userId, rankId, rankName, ranked. No name returns your own rank, and the whole server snapshot as a second value. Returns nil and a reason when the read fails.", "local r, all = getRank()\nprint(r.rankName, #all)" },
        { "getRankJson(playerName)", "Same data as getRank, encoded as a JSON string. No name encodes your rank, every ranked player and the ladder." },
        { "isRanked(playerName)", "Returns true when the server ranks that player above 0. No name checks you." },
        { "isAdmin(playerName)", "Returns true when that player's rank is Admin or higher, using the server ladder (fallback 5). No name checks you." },
        { "isMAS()", "Returns true when this game is Make a Server!." },
        { "getVersion()", "Returns the script version string." },
        { "getJoinCode()", "Returns the server join code in Make a Server!, or an empty string elsewhere." },
        { "getPlaceInfo()", "Returns placeId, gameId, jobId, isMAS, version, players, maxPlayers and joinCode for this server." },
        { "getPlaceInfoJson()", "Same as getPlaceInfo, encoded as JSON." },
        { "getPlayers()", "Returns every player in the server: name, displayName, userId, localPlayer, rankId, rankName, ranked.", "for _, p in ipairs(getPlayers()) do print(p.name, p.rankName) end" },
        { "getPlayersJson()", "Same as getPlayers, encoded as JSON." },
        { "getPresence()", "Returns the Users tab list: name, userName, userId, placeId, placeName, inServer, self, joinCode, version." },
        { "getPresenceJson()", "Same as getPresence, encoded as JSON." },
    })
    infoGroup("Events", {
        { "onJoin(fn)", "Runs fn when a player joins the server. Table: event=\"join\", plr, displayName, userId.", "onJoin(function(e) print(\"joined\", e.plr) end)" },
        { "onLeave(fn)", "Runs fn when a player leaves the server. Table: event=\"leave\", plr, displayName, userId." },
        { "onSpawn(fn)", "Runs fn when a player spawns, for players already here too. Table: event=\"spawn\", plr, displayName, userId, character (the character model Instance)." },
        { "onDeath(fn)", "Runs fn when a player's character dies. Table: event=\"death\", plr, displayName, userId." },
        { "onChat(fn)", "Runs fn when a player chats. Table: event=\"chat\", plr, displayName, userId, msg (the chat text).", "onChat(function(e) print(e.plr, e.msg) end)" },
        { "onTouch(classId, fn)", "Runs fn when a player touches the block with that ClassId. Table: event=\"touch\", plr, displayName, userId, blockId, part (name of the touched part), hit (the touched part Instance).", "onTouch(\"9201\", function(e) print(e.plr, e.part) end)" },
        { "onPrompt(classId, fn)", "Runs fn when a player triggers the ProximityPrompt with that ClassId. Table: event=\"prompt\", plr, displayName, userId, blockId, prompt (prompt name), promptInstance (the ProximityPrompt Instance)." },
        { "on...Json(fn)", "JSON twins: onJoinJson, onLeaveJson, onSpawnJson, onDeathJson, onChatJson, onTouchJson, onPromptJson. The callback gets a JSON string, not a table, with the same string and number fields. Instance fields (character, hit, promptInstance) stay out." },
        { "Field types", "event, plr, displayName, msg, blockId, part and prompt are strings. userId is a number. character, hit and promptInstance are Roblox Instances and appear in the table form only. Each call returns a stop function." },
        { "Example", "onChat(function(e) print(e.plr, e.msg) end). onChatJson(function(text) print(text) end) gets {\"event\":\"chat\",\"plr\":\"p0rtant\",\"displayName\":\"p0rtant\",\"userId\":7582175129,\"msg\":\"hello\"}." },
    })
    infoGroup("masInterpreter", {
        { "masInterpreter.version", "The script version string." },
        { "masInterpreter.toggle(enabled)", "Shows or hides the workspace visual overlay, the same as the visuals toggle." },
        { "masInterpreter.openGraph()", "Opens the logic graph window." },
        { "masInterpreter.refreshGraph()", "Rebuilds the logic graph from the workspace." },
        { "masInterpreter.graphToLuau()", "Returns the generated Luau code for the open graph.", "local code = masInterpreter.graphToLuau()\nprint(#code)" },
        { "masInterpreter.openGraphLuau()", "Opens the Luau export window and returns the code and whether it opened." },
        { "masInterpreter.setGraphFilter(kind, text)", "Filters graph nodes by kind and search text." },
        { "masInterpreter.openGraphFilters()", "Opens the graph type filter menu." },
        { "masInterpreter.exportGraphJson()", "Returns the open graph as a JSON snapshot." },
        { "masInterpreter.openGraphImport()", "Opens or closes the graph JSON import window." },
        { "masInterpreter.importGraphJson(json)", "Imports a graph JSON snapshot onto the workspace blocks. Returns the applied and missing counts.", "local applied, missing = masInterpreter.importGraphJson(json)\nprint(applied, missing)" },
        { "masInterpreter.openFireNode(fireNow, playerName)", "Opens the fire node section, can fire at once and pick the player." },
        { "masInterpreter.setFirePlayer(name)", "Sets the player the fire node fires for." },
        { "masInterpreter.showNodeSignals(index)", "Shows the signal card for a graph node (1-based index)." },
        { "masInterpreter.exportModel()", "Exports the workspace build to MAS_Models as JSON.", "masInterpreter.exportModel()" },
        { "masInterpreter.exportModelRbxm()", "Exports the workspace build to MAS_Models as RBXM." },
        { "masInterpreter.importModel(path)", "Imports a model file. Only in Make a Server!." },
        { "masInterpreter.openSearchHelp()", "Opens the graph search help window." },
        { "masInterpreter.openVacantIds()", "Opens the vacant ClassId window. Returns its text, count and whether it is open." },
        { "masInterpreter.closeVacantIds()", "Closes the vacant ClassId window." },
    })
    showEditorInfo = function(on)
        editorInfoShown = on == true
        infoPane.Visible = editorInfoShown
        editorScroll.Visible = not editorInfoShown
        if editorInfoShown then
            caret.Visible = false
            caretShown = false
            if EditorTab._currentLine then
                EditorTab._currentLine.Visible = false
            end
            pcall(function()
                editor:ReleaseFocus()
            end)
            infoPane.CanvasPosition = Vector2.new(0, 0)
        end
        updateChrome()
        refreshTabs()
    end
    task.spawn(function()
        while not unloaded do
            task.wait(0.2)
            if not unloaded and caret then
                local focused = false
                pcall(function()
                    focused = editor:IsFocused()
                end)
                if focused then
                    if os.clock() >= caretBlinkAt then
                        caretShown = not caretShown
                        caret.Visible = caretShown
                        caretBlinkAt = os.clock() + 0.5
                    end
                elseif caretShown or caret.Visible then
                    caret.Visible = false
                    caretShown = false
                end
            end
        end
    end)
    updateEditorLayout = function(skipSync)
        if unloaded or not editor then
            return
        end
        local text = editor.Text or ""
        local _, newlines = text:gsub("\n", "")
        local lines = newlines + 1
        local viewportHeight = editorScroll.AbsoluteSize.Y
        if viewportHeight < 20 and editorPane then
            viewportHeight = editorPane.AbsoluteSize.Y
        end
        if viewportHeight < 20 then
            viewportHeight = 320
        end
        local contentHeight = math.max(viewportHeight, lines * LINE_HEIGHT + 16)
        if contentHeight == layoutHeight and lines == layoutLines then
            return
        end
        layoutHeight = contentHeight
        content.Size = UDim2.new(1, 0, 0, contentHeight)
        gutterBg.Size = UDim2.new(0, 49, 0, contentHeight)
        gutterBorder.Size = UDim2.new(0, 1, 0, contentHeight)
        local innerHeight = math.max(contentHeight - 16, LINE_HEIGHT)
        gutter.Position = UDim2.new(0, 0, 0, 8)
        gutter.Size = UDim2.new(0, 48, 0, innerHeight)
        editor.Position = UDim2.new(0, 50, 0, 8)
        editor.Size = UDim2.new(1, -50, 0, innerHeight)
        if codeLayer then
            codeLayer.Position = editor.Position
            codeLayer.Size = editor.Size
            layoutCodeChunks()
        end
        selectionLayer.Position = editor.Position
        selectionLayer.Size = editor.Size
        selectionLayer.ClipsDescendants = true
        editorScroll.CanvasSize = UDim2.new(0, 0, 0, contentHeight)
        if lines ~= layoutLines then
            layoutLines = lines
            local numbers = {}
            for index = 1, lines do
                numbers[index] = tostring(index)
            end
            gutter.Text = table.concat(numbers, "\n")
        end
        if not skipSync then
            updateSelection()
            updateCaret()
        end
    end
    -- Repaints the colour layer from the TextBox contents. The layer is the
    -- only thing that draws characters, so it must never go blank: past the
    -- colour limit it falls back to plain, escaped text instead of nothing.
    local highlightSource = nil
    local highlightToken = 0
    applyHighlight = function()
        if unloaded or not editor or not codeLayer then
            return
        end
        local source = editor.Text or ""
        if type(highlightSource) == "string" and source == highlightSource then
            return
        end
        highlightSource = source
        if #source == 0 then
            setCodeText("")
        elseif #source > HIGHLIGHT_LIMIT then
            -- No colours, but still painted here: the text box shows nothing.
            setCodeText(synEscape(source))
        else
            setCodeText(syntaxHighlight(source))
        end
    end
    scheduleHighlight = function(immediate)
        highlightToken = highlightToken + 1
        if immediate or #(editor.Text or "") <= HIGHLIGHT_EAGER then
            -- A null highlightSource puts applyHighlight back to work after a
            -- repaint invalidated the painted text.
            if highlightSource == nil then
                highlightSource = false
            end
            applyHighlight()
            return
        end
        -- Big files: repaint a beat later. The layer keeps the previous text
        -- until then, which is invisible to the user because the box draws no
        -- glyphs of its own - there is nothing to double up against.
        local token = highlightToken
        task.delay(0.12, function()
            if not unloaded and token == highlightToken then
                applyHighlight()
            end
        end)
    end
    updateChrome = function()
        if unloaded or not editor then
            return
        end
        local text = editor.Text or ""
        local livePosition = editor.CursorPosition or -1
        if livePosition >= 1 then
            lastCursor = livePosition
        end
        local position = math.clamp(livePosition >= 1 and livePosition or lastCursor, 1, #text + 1)
        local row, column = lineIndex.locate(position)
        local totalLines = #lineIndex.ensure()
        statusPos.Text = string.format("Ln %d, Col %d", row + 1, column + 1)
        local buffer = activePath and buffers[activePath] or nil
        breadcrumbFile.Text = buffer and NS.editorPathBase(activePath) or "No file open"
        modifiedPill.Visible = buffer ~= nil and buffer.dirty == true
        hint.Visible = buffer == nil or #text == 0
        if buffer == nil then
            hint.Text = "No file open\nPress + for a new script, or open one from Files."
        else
            hint.Text = "Empty script\nStart typing, or paste a snippet."
        end
        editor.TextEditable = buffer ~= nil
        if os.clock() >= statusMessageUntil then
            if buffer then
                statusRight.Text = activePath .. "  ·  " .. tostring(totalLines) .. " lines"
                statusRight.TextColor3 = MUTED
            else
                statusRight.Text = "No file open"
                statusRight.TextColor3 = MUTED
            end
        end
        updateCaret()
        updateSelection()
        completion.update()
    end
    ----------------------------------------------------------------
    -- Find and replace
    -- A small overlay bar in the editor pane. It searches the active
    -- buffer case-insensitively, selects each match and can replace
    -- the current match or every match. The sidebar Find button and
    -- Ctrl+F while typing open it; Escape closes it.
    ----------------------------------------------------------------
    EditorTab.findToggle = (function()
        local UIS = game:GetService("UserInputService")
        local bar = make("Frame", {
            Name = "EditorFindBar",
            AnchorPoint = Vector2.new(1, 0),
            Position = UDim2.new(1, -8, 0, 6),
            Size = UDim2.new(0, 360, 0, 62),
            BackgroundColor3 = PANEL_SOFT,
            BorderSizePixel = 0,
            Visible = false,
            ZIndex = 20,
            Parent = editorPane,
        })
        rounded(bar, 6)
        outline(bar, BORDER, 0.4)
        local searchBox, searchWrap = makeTextInput(bar, "find text", CODE_FONT)
        searchWrap.Position = UDim2.new(0, 6, 0, 5)
        searchWrap.Size = UDim2.new(0, 150, 0, 22)
        local replaceBox, replaceWrap = makeTextInput(bar, "replace with", CODE_FONT)
        replaceWrap.Position = UDim2.new(0, 6, 0, 33)
        replaceWrap.Size = UDim2.new(0, 204, 0, 22)
        local matchCount = make("TextLabel", {
            Text = "",
            Font = CODE_FONT,
            TextSize = 9,
            TextColor3 = MUTED,
            TextXAlignment = Enum.TextXAlignment.Left,
            BackgroundTransparency = 1,
            Position = UDim2.new(0, 160, 0, 5),
            Size = UDim2.new(0, 52, 0, 22),
            ZIndex = 2,
            Parent = bar,
        })
        local function activeBuffer()
            return activePath ~= nil and buffers[activePath] ~= nil
        end
        local function matchesNow()
            local query = string.lower(searchBox.Text or "")
            local list = {}
            if query == "" then
                return list
            end
            local lower = string.lower(editor.Text or "")
            local from = 1
            while true do
                local s, e = string.find(lower, query, from, true)
                if not s then
                    break
                end
                list[#list + 1] = { s = s, e = e }
                from = e + 1
            end
            return list
        end
        local function refreshCount()
            if (searchBox.Text or "") == "" then
                matchCount.Text = ""
                return
            end
            local total = #matchesNow()
            matchCount.Text = tostring(total)
            matchCount.TextColor3 = total == 0 and ERROR_COLOR or MUTED
        end
        local function scrollToOffset(offset)
            local row = lineIndex.locate(offset)
            local paneHeight = editorScroll.AbsoluteSize.Y or 0
            local canvasHeight = editorScroll.CanvasSize.Y.Offset or 0
            local maxY = math.max(0, canvasHeight - paneHeight)
            local y = math.clamp(row * LINE_HEIGHT - 60, 0, maxY)
            if editorScroll.CanvasPosition.Y ~= y then
                editorScroll.CanvasPosition = Vector2.new(0, y)
            end
        end
        local function selectMatch(match, index, total)
            pcall(function()
                editor:CaptureFocus()
            end)
            editor.SelectionStart = match.s
            editor.CursorPosition = match.e + 1
            lastSelection = match.s
            lastCursor = match.e + 1
            scrollToOffset(match.s)
            matchCount.Text = tostring(index) .. "/" .. tostring(total)
            matchCount.TextColor3 = MUTED
            updateChrome()
            task.defer(function()
                if not unloaded then
                    updateChrome()
                    updateSelection()
                end
            end)
        end
        local function findStep(direction)
            if not activeBuffer() then
                setStatus("Open a file first.", true)
                return
            end
            local query = searchBox.Text or ""
            if query == "" then
                setStatus("Type something to find.", true)
                return
            end
            local list = matchesNow()
            if #list == 0 then
                matchCount.Text = "0"
                matchCount.TextColor3 = ERROR_COLOR
                setStatus("No matches for: " .. query, true)
                return
            end
            local live = editor.CursorPosition or -1
            local anchor = live >= 1 and live or lastCursor
            local chosenIndex = nil
            if direction < 0 then
                for index = #list, 1, -1 do
                    if list[index].e < anchor then
                        chosenIndex = index
                        break
                    end
                end
                if not chosenIndex then
                    chosenIndex = #list
                end
            else
                for index = 1, #list do
                    if list[index].s >= anchor then
                        chosenIndex = index
                        break
                    end
                end
                if not chosenIndex then
                    chosenIndex = 1
                end
            end
            selectMatch(list[chosenIndex], chosenIndex, #list)
        end
        local function replaceNext()
            if not activeBuffer() then
                setStatus("Open a file first.", true)
                return
            end
            local query = searchBox.Text or ""
            if query == "" then
                setStatus("Type something to find.", true)
                return
            end
            local replacement = replaceBox.Text or ""
            local text = editor.Text or ""
            local list = matchesNow()
            if #list == 0 then
                matchCount.Text = "0"
                matchCount.TextColor3 = ERROR_COLOR
                setStatus("No matches for: " .. query, true)
                return
            end
            local match = nil
            local selStart = editor.SelectionStart or -1
            local selEnd = editor.CursorPosition or -1
            if selStart >= 1 and selEnd >= 1 and selStart ~= selEnd then
                local a, b = math.min(selStart, selEnd), math.max(selStart, selEnd)
                if string.lower(string.sub(text, a, b - 1)) == string.lower(query) then
                    match = { s = a, e = b - 1 }
                end
            end
            if not match then
                local live = editor.CursorPosition or -1
                local anchor = live >= 1 and live or lastCursor
                local chosenIndex = nil
                for index = 1, #list do
                    if list[index].s >= anchor then
                        chosenIndex = index
                        break
                    end
                end
                if not chosenIndex then
                    chosenIndex = 1
                end
                match = list[chosenIndex]
            end
            local newText = string.sub(text, 1, match.s - 1) .. replacement .. string.sub(text, match.e + 1)
            editor.Text = newText
            local newCursor = match.s + #replacement
            pcall(function()
                editor:CaptureFocus()
            end)
            editor.CursorPosition = newCursor
            editor.SelectionStart = newCursor
            lastCursor = newCursor
            lastSelection = newCursor
            updateChrome()
            refreshCount()
            setStatus("Replaced 1 match.")
        end
        local function replaceAll()
            if not activeBuffer() then
                setStatus("Open a file first.", true)
                return
            end
            local query = searchBox.Text or ""
            if query == "" then
                setStatus("Type something to find.", true)
                return
            end
            local replacement = replaceBox.Text or ""
            local text = editor.Text or ""
            local lower = string.lower(text)
            local lowerQuery = string.lower(query)
            local pieces = {}
            local from = 1
            local pos = 1
            local count = 0
            while true do
                local s, e = string.find(lower, lowerQuery, from, true)
                if not s then
                    break
                end
                pieces[#pieces + 1] = string.sub(text, pos, s - 1)
                pieces[#pieces + 1] = replacement
                count = count + 1
                pos = e + 1
                from = e + 1
            end
            if count == 0 then
                matchCount.Text = "0"
                matchCount.TextColor3 = ERROR_COLOR
                setStatus("No matches for: " .. query, true)
                return
            end
            pieces[#pieces + 1] = string.sub(text, pos)
            local newText = table.concat(pieces)
            editor.Text = newText
            local newCursor = #newText + 1
            pcall(function()
                editor:CaptureFocus()
            end)
            editor.CursorPosition = newCursor
            editor.SelectionStart = newCursor
            lastCursor = newCursor
            lastSelection = newCursor
            updateChrome()
            refreshCount()
            setStatus("Replaced " .. tostring(count) .. (count == 1 and " match." or " matches."))
        end
        local function setOpen(open)
            if open then
                if editorInfoShown and showEditorInfo then
                    showEditorInfo(false)
                end
                if not bar.Visible then
                    bar.Visible = true
                    if activeBuffer() then
                        local selS = editor.SelectionStart or -1
                        local selC = editor.CursorPosition or -1
                        if selS >= 1 and selC >= 1 and selS ~= selC then
                            local a, b = math.min(selS, selC), math.max(selS, selC)
                            local selected = string.sub(editor.Text or "", a, b - 1)
                            if #selected > 0 and #selected <= 120 and not selected:find("\n", 1, true) then
                                searchBox.Text = selected
                            end
                        end
                    end
                    refreshCount()
                end
                task.defer(function()
                    if bar.Visible and not unloaded then
                        pcall(function()
                            searchBox:CaptureFocus()
                            searchBox.CursorPosition = #(searchBox.Text or "") + 1
                        end)
                    end
                end)
            elseif bar.Visible then
                bar.Visible = false
                pcall(function()
                    editor:CaptureFocus()
                end)
                updateChrome()
            end
        end
        local prevButton = makeButton(bar, "Prev", function() findStep(-1) end)
        prevButton.Position = UDim2.new(0, 214, 0, 5)
        prevButton.Size = UDim2.new(0, 44, 0, 22)
        local nextButton = makeButton(bar, "Next", function() findStep(1) end)
        nextButton.Position = UDim2.new(0, 260, 0, 5)
        nextButton.Size = UDim2.new(0, 44, 0, 22)
        local closeButton = makeButton(bar, "×", function() setOpen(false) end)
        closeButton.Position = UDim2.new(0, 306, 0, 5)
        closeButton.Size = UDim2.new(0, 48, 0, 22)
        local replaceButton = makeButton(bar, "Replace", function() replaceNext() end)
        replaceButton.Position = UDim2.new(0, 214, 0, 33)
        replaceButton.Size = UDim2.new(0, 62, 0, 22)
        local replaceAllButton = makeButton(bar, "Replace All", function() replaceAll() end, true)
        replaceAllButton.Position = UDim2.new(0, 280, 0, 33)
        replaceAllButton.Size = UDim2.new(0, 74, 0, 22)
        track(searchBox:GetPropertyChangedSignal("Text"):Connect(function()
            refreshCount()
        end))
        track(searchBox.FocusLost:Connect(function(enter)
            if enter then
                findStep(1)
            end
        end))
        track(replaceBox.FocusLost:Connect(function(enter)
            if enter then
                replaceNext()
            end
        end))
        track(editor:GetPropertyChangedSignal("Text"):Connect(function()
            if bar.Visible then
                refreshCount()
            end
        end))
        track(UIS.InputBegan:Connect(function(input)
            local key = input.KeyCode
            if key == Enum.KeyCode.F and (UIS:IsKeyDown(Enum.KeyCode.LeftControl) or UIS:IsKeyDown(Enum.KeyCode.RightControl)) then
                local editorFocused = false
                pcall(function()
                    editorFocused = editor:IsFocused()
                end)
                if editorFocused or bar.Visible then
                    setOpen(true)
                end
            elseif key == Enum.KeyCode.Escape and bar.Visible then
                local searchFocused, replaceFocused = false, false
                pcall(function()
                    searchFocused = searchBox:IsFocused()
                    replaceFocused = replaceBox:IsFocused()
                end)
                if searchFocused or replaceFocused then
                    setOpen(false)
                end
            end
        end))
        return function()
            setOpen(not bar.Visible)
        end
    end)()

    showBuffer = function(path)
        completion.disarm()
        local buffer = buffers[path]
        if not buffer then
            return
        end
        if editorInfoShown then
            editorInfoShown = false
            infoPane.Visible = false
            editorScroll.Visible = true
        end
        if activePath == path then
            selectedPath = path
            pcall(function()
                editor:CaptureFocus()
            end)
            updateChrome()
            refreshTabs()
            return
        end
        if activePath and buffers[activePath] and not loadingEditor then
            buffers[activePath].text = editor.Text
            buffers[activePath].cursor = editor.CursorPosition
        end
        activePath = path
        selectedPath = path
        loadingEditor = true
        editor.Text = buffer.text or ""
        editor.CursorPosition = math.clamp(buffer.cursor or 1, 1, #editor.Text + 1)
        loadingEditor = false
        editor.TextEditable = true
        editorScroll.CanvasPosition = Vector2.new(0, 0)
        updateEditorLayout()
        scheduleHighlight(true)
        updateChrome()
        refreshTabs()
        refreshFileList()
        task.defer(function()
            if not unloaded and activePath == path then
                updateEditorLayout()
                pcall(function()
                    editor:CaptureFocus()
                end)
            end
        end)
    end
    closeBuffer = function(path)
        local buffer = buffers[path]
        if not buffer then
            return
        end
        if activePath == path then
            buffer.text = editor.Text
            buffer.cursor = editor.CursorPosition
            buffer.dirty = (not buffer.exists) or (buffer.text ~= (buffer.savedText or ""))
        end
        local unsaved = buffer.dirty and (buffer.exists or #(buffer.text or "") > 0)
        if unsaved then
            local now = os.clock()
            if closeArmedPath ~= path or now - closeArmedAt > 4 then
                closeArmedPath = path
                closeArmedAt = now
                setStatus("Unsaved changes in " .. NS.editorPathBase(path) .. ". Click × again within 4 seconds to discard.", true)
                return
            end
        end
        closeArmedPath = nil
        closeArmedAt = 0
        local index = nil
        for position, bufferPath in ipairs(bufferOrder) do
            if bufferPath == path then
                index = position
                break
            end
        end
        if not index then
            return
        end
        local wasActive = activePath == path
        table.remove(bufferOrder, index)
        buffers[path] = nil
        if selectedPath == path then
            selectedPath = nil
        end
        if wasActive then
            activePath = nil
            local nextPath = bufferOrder[math.min(index, #bufferOrder)] or bufferOrder[#bufferOrder]
            if nextPath then
                showBuffer(nextPath)
            else
                resetEditor()
            end
        end
        refreshTabs()
        refreshFileList()
        updateChrome()
        setStatus("Closed " .. NS.editorPathBase(path))
    end
    openFile = function(path)
        path = NS.editorNormalizePath(path)
        if buffers[path] then
            showBuffer(path)
            return
        end
        if type(readfile) ~= "function" then
            setStatus("readfile is unavailable, so this executor cannot open files.", true)
            return
        end
        if isFolderPath(path) then
            -- A folder is not a buffer: readfile on it throws "Expected File But
            -- Got Folder", so browse into it instead of reporting an error.
            currentFolder = path
            selectedPath = path
            refreshFileList()
            setStatus("Folder: " .. path)
            return
        end
        local ok, contents = pcall(readfile, path)
        if not ok or type(contents) ~= "string" then
            setStatus("Could not open " .. path .. ": " .. tostring(contents), true)
            return
        end
        if #contents > MAX_EDITOR_CHARS then
            setStatus("File is " .. tostring(#contents) .. " characters; the editor stops at 195,000. Edit it outside the interpreter.", true)
            return
        end
        if contents:find("\0", 1, true) then
            setStatus("This looks like a binary file, so it was not opened.", true)
            return
        end
        local parent = NS.editorPathParent(path)
        if parent and isFolderPath(parent) then
            currentFolder = parent
        end
        buffers[path] = {
            text = contents,
            savedText = contents,
            exists = true,
            dirty = false,
            cursor = 1,
        }
        table.insert(bufferOrder, path)
        showBuffer(path)
        setStatus("Opened " .. path)
    end
    local function writeBuffer(buffer, target, oldPath)
        if type(writefile) ~= "function" then
            return false, "writefile is unavailable in this executor"
        end
        local parent = NS.editorPathParent(target)
        if parent then
            local ok, err = ensureFolder(parent)
            if not ok then
                return false, "Could not create " .. parent .. ": " .. tostring(err)
            end
        end
        local ok, err = pcall(writefile, target, buffer.text or "")
        if not ok then
            return false, tostring(err)
        end
        if oldPath and oldPath ~= target then
            buffers[oldPath] = nil
            for index, path in ipairs(bufferOrder) do
                if path == oldPath then
                    bufferOrder[index] = target
                    break
                end
            end
            activePath = target
            selectedPath = target
        end
        buffers[target] = buffer
        buffer.savedText = buffer.text or ""
        buffer.exists = true
        buffer.dirty = false
        local parentFolder = NS.editorPathParent(target)
        if parentFolder and isFolderPath(parentFolder) then
            currentFolder = parentFolder
        end
        return true
    end
    saveActive = function()
        local buffer = activePath and buffers[activePath] or nil
        if not buffer then
            setStatus("There is no file to save.", true)
            return
        end
        buffer.text = editor.Text
        buffer.cursor = editor.CursorPosition
        local ok, err = writeBuffer(buffer, activePath, nil)
        if not ok then
            setStatus("Save failed: " .. tostring(err), true)
            return
        end
        refreshTabs()
        refreshFileList()
        updateChrome()
        setStatus("Saved " .. activePath)
    end
    saveAs = function()
        local buffer = activePath and buffers[activePath] or nil
        if not buffer then
            setStatus("There is no file to save.", true)
            return
        end
        local raw = trim(nameBox.Text)
        if raw == "" then
            raw = NS.editorPathBase(activePath)
        end
        local target = NS.editorResolvePath(raw, currentFolder)
        if not target then
            setStatus("Save As needs a file name or path.", true)
            return
        end
        target = NS.editorEnsureExtension(target, ".luau")
        if isFolderPath(target) then
            setStatus("That path is a folder. Choose a file name.", true)
            return
        end
        if target ~= activePath and buffers[target] then
            setStatus("That file is already open in another tab; close it first.", true)
            return
        end
        buffer.text = editor.Text
        buffer.cursor = editor.CursorPosition
        local ok, err = writeBuffer(buffer, target, activePath)
        if not ok then
            setStatus("Save As failed: " .. tostring(err), true)
            return
        end
        nameBox.Text = ""
        refreshTabs()
        refreshFileList()
        updateChrome()
        setStatus("Saved " .. target)
    end
    newBuffer = function(useName)
        local raw = useName and trim(nameBox.Text) or ""
        local path
        if raw ~= "" then
            path = NS.editorResolvePath(raw, currentFolder)
            if not path then
                setStatus("Enter a file name or path first.", true)
                return
            end
            path = NS.editorEnsureExtension(path, ".luau")
        else
            path = nextUntitledPath()
        end
        if isFolderPath(path) then
            setStatus("That path is a folder. Choose a file name.", true)
            return
        end
        if buffers[path] then
            showBuffer(path)
            return
        end
        if isFilePath(path) then
            openFile(path)
            if raw ~= "" then
                nameBox.Text = ""
            end
            return
        end
        local parent = NS.editorPathParent(path)
        if parent and isFolderPath(parent) then
            currentFolder = parent
        end
        buffers[path] = {
            text = "",
            savedText = "",
            exists = false,
            dirty = true,
            cursor = 1,
        }
        table.insert(bufferOrder, path)
        selectedPath = path
        showBuffer(path)
        if raw ~= "" then
            nameBox.Text = ""
        end
        setStatus("New unsaved buffer. Press Save to write it.")
        task.defer(function()
            pcall(function()
                editor:CaptureFocus()
            end)
        end)
    end
    -- Opens text as an unsaved editor buffer without writing a file. The
    -- Logic graph's View in editor button calls this.
    editorOpenText = function(name, text)
        local raw = trim(tostring(name or ""))
        local path = NS.editorResolvePath(raw ~= "" and raw or "LogicGraph.luau", EDITOR_ROOT)
        if not path then
            return nil, "That file name is not valid."
        end
        path = NS.editorEnsureExtension(path, ".luau")
        if isFolderPath(path) then
            return nil, "That path is a folder."
        end
        if buffers[path] and buffers[path].dirty and pathExists(path) then
            path = nextUntitledPath()
        end
        local payload = tostring(text or "")
        if buffers[path] then
            buffers[path].text = payload
            buffers[path].cursor = 1
            buffers[path].dirty = true
            showBuffer(path)
        else
            buffers[path] = {
                text = payload,
                savedText = "",
                exists = isFilePath(path),
                dirty = true,
                cursor = 1,
            }
            table.insert(bufferOrder, path)
            showBuffer(path)
        end
        if activePath == path then
            loadingEditor = true
            editor.Text = payload
            editor.CursorPosition = 1
            loadingEditor = false
            updateEditorLayout()
            scheduleHighlight(true)
            updateChrome()
        end
        setStatus("Opened " .. path .. " in the editor. Press Save in the editor to write it.")
        return path
    end
    newFolder = function()
        local raw = trim(nameBox.Text)
        if raw == "" then
            setStatus("Type a folder name or path first.", true)
            return
        end
        local path = NS.editorResolvePath(raw, currentFolder)
        if not path then
            setStatus("That folder path is not valid.", true)
            return
        end
        if pathExists(path) then
            setStatus("That path already exists.", true)
            return
        end
        local ok, err = ensureFolder(path)
        if not ok then
            setStatus("Could not create folder: " .. tostring(err), true)
            return
        end
        nameBox.Text = ""
        selectedPath = path
        refreshFileList()
        setStatus("Created folder " .. path)
    end
    renameSelection = function()
        local path = selectedPath or activePath
        if not path then
            setStatus("Select a file or folder in Files first.", true)
            return
        end
        local raw = trim(nameBox.Text)
        if raw == "" then
            setStatus("Type the new name in the name box first.", true)
            return
        end
        if raw:find("/", 1, true) or raw:find("\\", 1, true) then
            setStatus("Rename takes a name, not a path. Use Save As for a new path.", true)
            return
        end
        local isFolder = isFolderPath(path)
        local buffer = buffers[path]
        local parent = NS.editorPathParent(path)
        if not parent then
            setStatus("This path cannot be renamed from the editor.", true)
            return
        end
        local targetName = raw
        if not isFolder and not NS.editorHasExtension(targetName) then
            local oldExtension = NS.editorPathBase(path):match("%.[%w]+$")
            targetName = targetName .. (oldExtension or ".luau")
        end
        local target = NS.editorJoinPath(parent, targetName)
        if target == path then
            setStatus("That is already the current name.", true)
            return
        end
        if isFolder and isPathWithin(target, path) then
            setStatus("A folder cannot be moved inside itself.", true)
            return
        end
        if buffers[target] then
            setStatus("That file is already open in another tab.", true)
            return
        end
        if pathExists(target) then
            setStatus("A file or folder with that name already exists.", true)
            return
        end
        if buffer and not buffer.exists and not isFolder then
            updateEditorPaths(path, target)
            selectedPath = target
            nameBox.Text = ""
            refreshTabs()
            refreshFileList()
            updateChrome()
            setStatus("Renamed unsaved buffer to " .. target)
            return
        end
        local ok, err
        if isFolder then
            if type(renamefile) ~= "function" then
                setStatus("This executor cannot rename folders; renamefile is unavailable.", true)
                return
            end
            ok, err = pcall(renamefile, path, target)
            if ok and (not pathExists(target) or pathExists(path)) then
                ok = false
                err = "renamefile did not move the folder"
            end
        else
            if type(renamefile) == "function" then
                ok, err = pcall(renamefile, path, target)
                if ok and (not pathExists(target) or pathExists(path)) then
                    ok = false
                    err = "renamefile did not move the file"
                end
            end
            if not ok then
                if type(readfile) ~= "function" or type(writefile) ~= "function" then
                    setStatus("Rename failed: " .. tostring(err), true)
                    return
                end
                if type(delfile) ~= "function" then
                    setStatus("Rename failed: delfile is unavailable, so the old copy cannot be removed.", true)
                    return
                end
                local readOk, contents = pcall(readfile, path)
                if not readOk or type(contents) ~= "string" then
                    setStatus("Rename failed: " .. tostring(contents), true)
                    return
                end
                local wrote, writeErr = pcall(writefile, target, contents)
                if not wrote then
                    setStatus("Rename failed: " .. tostring(writeErr), true)
                    return
                end
                local removedOk, removeErr = pcall(delfile, path)
                local removed = removedOk and not pathExists(path)
                ok = true
                if removed then
                    err = nil
                elseif removedOk then
                    err = "the copy was written but the old file still exists"
                else
                    err = "the copy was written but the old file could not be removed: " .. tostring(removeErr)
                end
            end
        end
        if not ok then
            setStatus("Rename failed: " .. tostring(err), true)
            return
        end
        updateEditorPaths(path, target)
        selectedPath = target
        nameBox.Text = ""
        refreshTabs()
        refreshFileList()
        updateChrome()
        if err then
            setStatus("Renamed to " .. target .. " (" .. tostring(err) .. ").", true)
        else
            setStatus("Renamed to " .. target)
        end
    end
    local function deleteFolderTree(path)
        if type(listfiles) ~= "function" then
            return false, "listfiles is unavailable, so the folder cannot be emptied"
        end
        if type(delfolder) ~= "function" then
            return false, "delfolder is unavailable"
        end
        local listed, items = pcall(listfiles, path)
        if not listed or type(items) ~= "table" then
            return false, tostring(items)
        end
        for _, raw in ipairs(items) do
            local name = tostring(raw)
            if name ~= "." and name ~= ".." then
                local child = editorListedPath(path, name)
                local relative = child and editorRelativePath(path, child)
                if not relative or relative:find("/", 1, true) then
                    -- Skip the folder itself and anything deeper: recursing handles
                    -- subfolders, and a recursive listfiles would delete twice.
                elseif not isPathWithin(child, path) then
                    return false, "refusing to delete outside " .. path
                elseif isFolderPath(child) then
                    local childOk, childErr = deleteFolderTree(child)
                    if not childOk then
                        return false, childErr
                    end
                else
                    if type(delfile) ~= "function" then
                        return false, "delfile is unavailable, so " .. child .. " cannot be removed"
                    end
                    local fileOk, fileErr = pcall(delfile, child)
                    if not fileOk then
                        return false, tostring(fileErr)
                    end
                end
            end
        end
        local folderOk, folderErr = pcall(delfolder, path)
        if not folderOk then
            return false, tostring(folderErr)
        end
        if pathExists(path) then
            return false, "the folder still exists after delfolder"
        end
        return true
    end
    deleteSelection = function()
        local path = selectedPath or activePath
        if not path then
            setStatus("Select a file or folder in Files first.", true)
            return
        end
        local normalized = NS.editorNormalizePath(path)
        local base = NS.editorPathBase(normalized)
        local hasDotSegment = normalized:find("/../", 1, true) ~= nil
            or normalized:find("/./", 1, true) ~= nil
            or normalized:sub(1, 3) == "../"
            or normalized:sub(1, 2) == "./"
        if normalized == "" or normalized == "/" or normalized:match("^%a:/?$") or base == "." or base == ".." or hasDotSegment then
            setStatus("Refusing to delete a filesystem root or a path containing . or .. segments.", true)
            return
        end
        if normalized == EDITOR_ROOT then
            setStatus("Refusing to delete the MAS_Code editor root; delete its files or subfolders instead.", true)
            return
        end
        local isFolder = isFolderPath(path)
        for _, bufferPath in ipairs(bufferOrder) do
            local buffer = buffers[bufferPath]
            if buffer and buffer.dirty and isPathWithin(bufferPath, path) then
                setStatus("Save or discard " .. NS.editorPathBase(bufferPath) .. " before deleting it.", true)
                return
            end
        end
        local now = os.clock()
        if lastDeletePath ~= path or now - lastDeleteAt > 6 then
            lastDeletePath = path
            lastDeleteAt = now
            setStatus("Click Delete again within 6 seconds to remove " .. NS.editorPathBase(path) .. ".", true)
            return
        end
        lastDeletePath = nil
        lastDeleteAt = 0
        local ok, err
        if isFolder then
            if type(delfolder) ~= "function" then
                setStatus("This executor cannot delete folders; delfolder is unavailable.", true)
                return
            end
            ok, err = pcall(delfolder, path)
            if ok and pathExists(path) then
                ok = false
                err = "delfolder reported success but the folder still exists"
            end
            if not ok and type(listfiles) == "function" and type(delfile) == "function" then
                local treeOk, treeErr = deleteFolderTree(path)
                ok = treeOk
                err = treeErr
            end
        else
            if type(delfile) ~= "function" then
                setStatus("This executor cannot delete files; delfile is unavailable.", true)
                return
            end
            ok, err = pcall(delfile, path)
            if ok and pathExists(path) then
                ok = false
                err = "delfile reported success but the file still exists"
            end
        end
        if not ok then
            refreshFileList()
            setStatus("Delete failed: " .. tostring(err), true)
            return
        end
        local removedActive = false
        for index = #bufferOrder, 1, -1 do
            local bufferPath = bufferOrder[index]
            if isPathWithin(bufferPath, path) then
                if bufferPath == activePath then
                    removedActive = true
                end
                if bufferPath == selectedPath then
                    selectedPath = nil
                end
                buffers[bufferPath] = nil
                table.remove(bufferOrder, index)
            end
        end
        if currentFolder and isPathWithin(currentFolder, path) then
            currentFolder = NS.editorPathParent(path) or EDITOR_ROOT
        end
        if removedActive then
            activePath = nil
            local nextPath = bufferOrder[#bufferOrder]
            if nextPath then
                showBuffer(nextPath)
            else
                resetEditor()
            end
        end
        selectedPath = nil
        refreshTabs()
        refreshFileList()
        updateChrome()
        setStatus("Deleted " .. path)
    end
    goToPath = function()
        local raw = trim(pathBox.Text)
        if raw == "" then
            setStatus("Type a folder or file path first.", true)
            return
        end
        local path = NS.editorResolvePath(raw, currentFolder)
        if not path then
            setStatus("That path is not valid.", true)
            return
        end
        if isFolderPath(path) then
            currentFolder = path
            selectedPath = path
            refreshFileList()
            setStatus("Folder: " .. path)
        elseif isFilePath(path) then
            openFile(path)
        else
            setStatus("Path not found: " .. path, true)
        end
    end
    checkSyntax = function()
        if type(loadstring) ~= "function" then
            setStatus("loadstring is unavailable, so syntax cannot be checked.", true)
            return
        end
        local source = editor.Text or ""
        local ok, chunk, err = pcall(loadstring, source, "@" .. (activePath or "MAS_Code/editor.luau"))
        if not ok then
            setStatus("Syntax error: " .. tostring(chunk), true)
            return
        end
        if not chunk then
            setStatus("Syntax error: " .. tostring(err), true)
            return
        end
        setStatus("Syntax OK: " .. tostring(#source) .. " characters.")
    end
    -- LocalRequire: modules for the editor, deliberately not called "require"
    -- so Roblox's own require keeps working inside Run and Exec (it can load
    -- replicated ModuleScripts from a chunk, asset ids are blocked on the
    -- client). A chunk resolves "./util" next to the file it was run from and
    -- "lib/util" from the MAS_Code root; loaded modules are cached and nested
    -- requires resolve next to the module that made them.
    local requireFolder = setmetatable({}, { __mode = "k" })
    local requireCache = {}
    local requireLoading = {}
    local function requireFolderOf(path)
        if type(path) == "string" and path ~= "" then
            local parent = NS.editorPathParent(path)
            if parent and parent ~= "" then
                return parent
            end
        end
        return EDITOR_ROOT
    end
    local function requireCandidates(baseFolder, target)
        local raw = tostring(target or ""):gsub("^%s+", ""):gsub("%s+$", "")
        local tried = {}
        if raw == "" then
            return nil, tried
        end
        local folders = { baseFolder or EDITOR_ROOT }
        if raw:sub(1, 1) ~= "." and folders[1] ~= EDITOR_ROOT then
            folders[#folders + 1] = EDITOR_ROOT
        end
        for _, folder in ipairs(folders) do
            local bases = {}
            local resolved = NS.editorResolvePath(raw, folder)
            if resolved then
                bases[1] = resolved
                -- "lib.util" is the Roblox spelling, so try it as a path too.
                if not raw:find("/", 1, true) and raw:find(".", 1, true)
                    and not raw:match("%.luau$") and not raw:match("%.lua$") then
                    local dotted = NS.editorResolvePath((raw:gsub("%.", "/")), folder)
                    if dotted then
                        bases[#bases + 1] = dotted
                    end
                end
            end
            for _, base in ipairs(bases) do
                local names = {}
                if base:match("%.luau$") or base:match("%.lua$") then
                    names[1] = base
                else
                    names[1] = base .. ".luau"
                    names[2] = base .. ".lua"
                    names[3] = base .. "/init.luau"
                end
                for _, name in ipairs(names) do
                    if isFilePath(name) then
                        return name, tried
                    end
                    tried[#tried + 1] = name
                end
            end
        end
        return nil, tried
    end
    local function requireLoad(baseFolder, target)
        local kind = typeof and typeof(target) or type(target)
        if kind == "Instance" or kind == "userdata" or kind == "number" then
            -- Instances and asset ids are Roblox's business, not the file loader.
            return require(target)
        end
        local path, tried = requireCandidates(baseFolder, target)
        if not path then
            error(string.format('LocalRequire: no module "%s" (tried %s)', tostring(target), table.concat(tried, ", ")), 2)
        end
        if requireCache[path] ~= nil then
            return requireCache[path]
        end
        if requireLoading[path] then
            error('LocalRequire: circular require of "' .. path .. '"', 2)
        end
        local readOk, text = pcall(readfile, path)
        if not readOk or type(text) ~= "string" then
            error("LocalRequire: could not read " .. path .. " (" .. tostring(text) .. ")", 2)
        end
        local chunk, compileErr = loadstring(text, "@" .. path)
        if not chunk then
            error("LocalRequire: " .. path .. ": " .. tostring(compileErr), 2)
        end
        requireLoading[path] = true
        local thread = coroutine.running() or "main"
        local previous = requireFolder[thread]
        requireFolder[thread] = requireFolderOf(path)
        local okRun, result = pcall(chunk)
        requireFolder[thread] = previous
        requireLoading[path] = nil
        if not okRun then
            error("LocalRequire: " .. path .. ": " .. tostring(result), 0)
        end
        if result == nil then
            result = true
        end
        requireCache[path] = result
        return result
    end
    local function localRequire(target)
        local thread = coroutine.running() or "main"
        return requireLoad(requireFolder[thread] or EDITOR_ROOT, target)
    end
    -- ExecuteCommand: the editor's own command API. Any script run from the
    -- editor can call ExecuteCommand("speed me 50") and it sends the text to
    -- HD Admin's RequestCommand, the same way the Server tab does. It returns
    -- true plus the sent text, or false plus the reason it was refused.
    if type(getgenv) == "function" then
        local globals = getgenv()
        local function executeCommand(command)
            return NS.sendServerCommand(command)
        end
        -- Every Editor Run and Exec chunk sees these as plain globals, with no
        -- setup step: call MAS_StopClientReading(), ExecuteCommand("...") and so
        -- on directly. The stop function works even before any generated graph
        -- script has registered itself, and returns how many scripts it stopped.
        local function stopClientReading()
            local stops = globals.MAS_LogicGraphStops
            local count = 0
            if type(stops) == "table" then
                for index = #stops, 1, -1 do
                    local fn = stops[index]
                    if type(fn) == "function" then
                        pcall(fn)
                        count = count + 1
                    end
                end
                table.clear(stops)
            end
            return count
        end
        local installed = {
            LocalRequire = localRequire,
            ExecuteCommand = executeCommand,
            MAS_StopClientReading = stopClientReading,
        }
        -- Event hooks for Editor scripts. Each on... global takes a callback and
        -- returns a stop function. The callback gets one table; the ...Json
        -- twin gets the same fields as a JSON string, for example
        -- {"event":"chat","plr":"p0rtant","msg":"hello"}. The handlers live in
        -- nested functions so setupEditorTab keeps its registers.
        local function addEventApis()
            local evHttp = game:GetService("HttpService")
            local evPlayers = game:GetService("Players")
            local function encode(value)
                local ok, text = pcall(function()
                    return evHttp:JSONEncode(value)
                end)
                if ok then
                    return text
                end
                return nil
            end
            local function playerFields(player)
                return {
                    plr = player.Name,
                    displayName = player.DisplayName,
                    userId = player.UserId,
                }
            end
            local function payload(eventName, player, extra)
                local data = playerFields(player)
                data.event = eventName
                for key, value in pairs(extra or {}) do
                    data[key] = value
                end
                return data
            end
            -- JSON cannot encode Instances, so only plain values pass through.
            local function plain(value)
                local out = {}
                for key, item in pairs(value) do
                    local kind = type(item)
                    if kind == "string" or kind == "number" or kind == "boolean" then
                        out[key] = item
                    end
                end
                return out
            end
            local function listen(name, jsonName, wire)
                local function make(jsonMode)
                    return function(fn)
                        if type(fn) ~= "function" then
                            return function() end
                        end
                        local stopped = false
                        local connections = {}
                        local function emit(data)
                            if stopped then
                                return
                            end
                            if jsonMode then
                                local text = encode(plain(data))
                                if text then
                                    pcall(fn, text)
                                end
                            else
                                pcall(fn, data)
                            end
                        end
                        for _, connection in ipairs(wire(emit) or {}) do
                            connections[#connections + 1] = track(connection)
                        end
                        return function()
                            if stopped then
                                return
                            end
                            stopped = true
                            for _, connection in ipairs(connections) do
                                pcall(function()
                                    connection:Disconnect()
                                end)
                            end
                            table.clear(connections)
                        end
                    end
                end
                installed[name] = make(false)
                installed[jsonName] = make(true)
            end
            listen("onJoin", "onJoinJson", function(emit)
                return {
                    evPlayers.PlayerAdded:Connect(function(player)
                        emit(payload("join", player))
                    end),
                }
            end)
            listen("onLeave", "onLeaveJson", function(emit)
                return {
                    evPlayers.PlayerRemoving:Connect(function(player)
                        emit(payload("leave", player))
                    end),
                }
            end)
            listen("onChat", "onChatJson", function(emit)
                local made = {}
                local function hook(player)
                    made[#made + 1] = player.Chatted:Connect(function(message)
                        emit(payload("chat", player, { msg = tostring(message) }))
                    end)
                end
                made[#made + 1] = evPlayers.PlayerAdded:Connect(hook)
                for _, player in ipairs(evPlayers:GetPlayers()) do
                    hook(player)
                end
                return made
            end)
            listen("onSpawn", "onSpawnJson", function(emit)
                local made = {}
                local function hook(player)
                    made[#made + 1] = player.CharacterAdded:Connect(function(character)
                        emit(payload("spawn", player, { character = character }))
                    end)
                    if player.Character then
                        emit(payload("spawn", player, { character = player.Character }))
                    end
                end
                made[#made + 1] = evPlayers.PlayerAdded:Connect(hook)
                for _, player in ipairs(evPlayers:GetPlayers()) do
                    hook(player)
                end
                return made
            end)
            listen("onDeath", "onDeathJson", function(emit)
                local made = {}
                local function hookCharacter(player, character)
                    local humanoid = character:FindFirstChildOfClass("Humanoid")
                    if not humanoid then
                        local ok, found = pcall(function()
                            return character:WaitForChild("Humanoid", 5)
                        end)
                        humanoid = ok and found or nil
                    end
                    if not humanoid then
                        return
                    end
                    made[#made + 1] = humanoid.Died:Connect(function()
                        emit(payload("death", player))
                    end)
                end
                local function hook(player)
                    made[#made + 1] = player.CharacterAdded:Connect(function(character)
                        hookCharacter(player, character)
                    end)
                    if player.Character then
                        hookCharacter(player, player.Character)
                    end
                end
                made[#made + 1] = evPlayers.PlayerAdded:Connect(hook)
                for _, player in ipairs(evPlayers:GetPlayers()) do
                    hook(player)
                end
                return made
            end)
            local function findBlock(wanted)
                for _, object in ipairs(workspace:GetDescendants()) do
                    if object:IsA("BasePart") then
                        for _, id in ipairs(NS.getClassIds(object)) do
                            if id == wanted then
                                return object
                            end
                        end
                    end
                end
                return nil
            end
            local function findPrompt(wanted)
                for _, object in ipairs(workspace:GetDescendants()) do
                    if object:IsA("ProximityPrompt") then
                        for _, id in ipairs(NS.getClassIds(object)) do
                            if id == wanted then
                                return object
                            end
                        end
                        if object.Parent then
                            for _, id in ipairs(NS.getClassIds(object.Parent)) do
                                if id == wanted then
                                    return object
                                end
                            end
                        end
                    end
                end
                return nil
            end
            local function listenTouch(jsonMode)
                return function(classId, fn)
                    if type(fn) ~= "function" then
                        return function() end
                    end
                    local wanted = tostring(classId)
                    local part = findBlock(wanted)
                    if not part then
                        warn("[MAS] onTouch: no block with ClassId " .. wanted)
                        return function() end
                    end
                    local stopped = false
                    local connection = track(part.Touched:Connect(function(hit)
                        if stopped then
                            return
                        end
                        local player = evPlayers:GetPlayerFromCharacter(hit.Parent)
                        if not player then
                            return
                        end
                        local data = payload("touch", player, { blockId = wanted, part = hit.Name })
                        if jsonMode then
                            local text = encode(plain(data))
                            if text then
                                pcall(fn, text)
                            end
                        else
                            data.hit = hit
                            pcall(fn, data)
                        end
                    end))
                    return function()
                        if stopped then
                            return
                        end
                        stopped = true
                        pcall(function()
                            connection:Disconnect()
                        end)
                    end
                end
            end
            local function listenPrompt(jsonMode)
                return function(classId, fn)
                    if type(fn) ~= "function" then
                        return function() end
                    end
                    local wanted = tostring(classId)
                    local prompt = findPrompt(wanted)
                    if not prompt then
                        warn("[MAS] onPrompt: no prompt with ClassId " .. wanted)
                        return function() end
                    end
                    local stopped = false
                    local connection = track(prompt.Triggered:Connect(function(player)
                        if stopped then
                            return
                        end
                        local data = payload("prompt", player, { blockId = wanted, prompt = prompt.Name })
                        if jsonMode then
                            local text = encode(plain(data))
                            if text then
                                pcall(fn, text)
                            end
                        else
                            data.promptInstance = prompt
                            pcall(fn, data)
                        end
                    end))
                    return function()
                        if stopped then
                            return
                        end
                        stopped = true
                        pcall(function()
                            connection:Disconnect()
                        end)
                    end
                end
            end
            installed.onTouch = listenTouch(false)
            installed.onTouchJson = listenTouch(true)
            installed.onPrompt = listenPrompt(false)
            installed.onPromptJson = listenPrompt(true)
        end
        -- Data collectors: read-only helpers for Editor scripts. They live in
        -- one nested function so this big setup function stays under Luau's
        -- 200 register limit.
        local function addDataApis()
            local dataHttp = game:GetService("HttpService")
            local function jsonEncode(value)
                local ok, encoded = pcall(function()
                    return dataHttp:JSONEncode(value)
                end)
                if ok then
                    return encoded
                end
                return nil, tostring(encoded)
            end
            local function rankLabel(rankId, ladder)
                if ladder and ladder[rankId] then
                    return ladder[rankId]
                end
                return "Rank " .. tostring(rankId)
            end
            local function readServerRanks()
                local ranks, err = NS.hdInvoke("RetrieveServerRanks")
                if type(ranks) ~= "table" then
                    return nil, tostring(err or "no data")
                end
                return ranks, nil
            end
            local function readRankLadder()
                local names = {}
                local info = NS.hdInvoke("RetrieveRanksInfo")
                if type(info) == "table" and type(info.Ranks) == "table" then
                    for _, pair in ipairs(info.Ranks) do
                        if type(pair) == "table" then
                            local id = tonumber(pair[1])
                            if id then
                                names[id] = tostring(pair[2])
                            end
                        end
                    end
                end
                return names
            end
            local function getRank(playerName)
                local me = game:GetService("Players").LocalPlayer
                local wanted = playerName ~= nil and tostring(playerName) or (me and me.Name or "")
                local ranks, err = readServerRanks()
                if not ranks then
                    return nil, err
                end
                local ladder = readRankLadder()
                local list = {}
                local found = nil
                for _, entry in ipairs(ranks) do
                    local player = entry.Player
                    local isInstance = typeof(player) == "Instance"
                    local name = isInstance and player.Name or tostring(player)
                    local rankId = tonumber(entry.RankId) or 0
                    local item = {
                        name = name,
                        displayName = isInstance and player.DisplayName or name,
                        userId = isInstance and player.UserId or nil,
                        rankId = rankId,
                        rankName = rankLabel(rankId, ladder),
                        ranked = rankId > 0,
                    }
                    list[#list + 1] = item
                    if string.lower(name) == string.lower(wanted) then
                        found = item
                    end
                end
                if not found then
                    found = {
                        name = wanted,
                        displayName = (me and playerName == nil) and me.DisplayName or wanted,
                        userId = (me and playerName == nil) and me.UserId or nil,
                        rankId = 0,
                        rankName = rankLabel(0, ladder),
                        ranked = false,
                    }
                end
                if playerName ~= nil then
                    return found
                end
                -- No name: the local player's rank first, then the full snapshot.
                return found, { player = found, players = list, ladder = ladder }
            end
            local function getRankJson(playerName)
                local first, second = getRank(playerName)
                if first == nil then
                    return nil, second
                end
                return jsonEncode(playerName ~= nil and first or second)
            end
            local function isRanked(playerName)
                local rank = getRank(playerName)
                return rank ~= nil and rank.ranked == true
            end
            local function isAdmin(playerName)
                local rank = getRank(playerName)
                if rank == nil then
                    return false
                end
                return rank.rankId >= NS.adminRankId()
            end
            local function isMAS()
                return IS_MAS == true
            end
            local function getVersion()
                return SCRIPT_VERSION
            end
            local function getJoinCode()
                local ok, code = pcall(NS.joinCodeForThisServer)
                if ok and type(code) == "string" then
                    return code
                end
                return ""
            end
            local function getPlaceInfo()
                local players = game:GetService("Players")
                return {
                    placeId = game.PlaceId,
                    gameId = game.GameId,
                    jobId = game.JobId or "",
                    isMAS = IS_MAS == true,
                    version = SCRIPT_VERSION,
                    players = #players:GetPlayers(),
                    maxPlayers = players.MaxPlayers,
                    joinCode = getJoinCode(),
                }
            end
            local function getPlayers()
                local players = game:GetService("Players")
                local ranks = readServerRanks() or {}
                local ladder = readRankLadder()
                local byName = {}
                for _, entry in ipairs(ranks) do
                    local player = entry.Player
                    local name = typeof(player) == "Instance" and player.Name or tostring(player)
                    byName[string.lower(name)] = entry
                end
                local me = players.LocalPlayer
                local list = {}
                for _, player in ipairs(players:GetPlayers()) do
                    local entry = byName[string.lower(player.Name)]
                    local rankId = entry and (tonumber(entry.RankId) or 0) or 0
                    list[#list + 1] = {
                        name = player.Name,
                        displayName = player.DisplayName,
                        userId = player.UserId,
                        localPlayer = player == me,
                        rankId = rankId,
                        rankName = rankLabel(rankId, ladder),
                        ranked = rankId > 0,
                    }
                end
                return list
            end
            local function getPresence()
                local ok, list = pcall(presence.list)
                if not ok or type(list) ~= "table" then
                    return {}
                end
                local rows = {}
                for _, item in ipairs(list) do
                    local entry = item.entry or {}
                    rows[#rows + 1] = {
                        name = entry.name,
                        userName = entry.userName,
                        userId = entry.user,
                        placeId = entry.place,
                        placeName = entry.placeName,
                        inServer = item.inServer == true,
                        self = item.self == true,
                        joinCode = item.joinCode,
                        version = entry.version,
                    }
                end
                return rows
            end
            installed.getRank = getRank
            installed.getRankJson = getRankJson
            installed.isRanked = isRanked
            installed.isAdmin = isAdmin
            installed.isMAS = isMAS
            installed.getVersion = getVersion
            installed.getJoinCode = getJoinCode
            installed.getPlaceInfo = getPlaceInfo
            installed.getPlaceInfoJson = function()
                return jsonEncode(getPlaceInfo())
            end
            installed.getPlayers = getPlayers
            installed.getPlayersJson = function()
                return jsonEncode(getPlayers())
            end
            installed.getPresence = getPresence
            installed.getPresenceJson = function()
                return jsonEncode(getPresence())
            end
        end
        addDataApis()
        addEventApis()
        local previous = {}
        for name, fn in pairs(installed) do
            previous[name] = globals[name]
            globals[name] = fn
        end
        editorModuleRestore = function()
            for name, fn in pairs(installed) do
                if globals[name] == fn then
                    globals[name] = previous[name]
                end
            end
        end
    end
    -- Exec = run mode for a fragment: the selected text, or the whole buffer when
    -- nothing is selected. Single-line fragments are first tried as expressions so
    -- that "1 + 1" answers 2, then fall back to a normal statement chunk.
    ----------------------------------------------------------------
    -- print / warn / error capture
    -- The console shows what the script the editor runs says, plus anything
    -- else that prints while a run is in flight. The originals are captured
    -- once at install time and restored on teardown, so a reload cannot wrap
    -- a wrapper and double every line.
    ----------------------------------------------------------------
    local realPrint = rawget(getfenv(), "print") or print
    local realWarn = rawget(getfenv(), "warn")
    local realRbxError = rawget(getfenv(), "error")
    local runDepth = 0
    local function formatArgs(...)
        local count = select("#", ...)
        local pieces = {}
        for index = 1, count do
            local value = select(index, ...)
            local ok, text = pcall(tostring, value)
            pieces[index] = ok and text or tostring(typeof(value))
        end
        return table.concat(pieces, " ")
    end
    local function consoleOrStatus(kind, text)
        consolePush(kind, text)
        setStatus(text, kind == "error" or kind == "warn")
    end
    local function installConsoleHook()
        if consoleHook or type(realPrint) ~= "function" then
            return
        end
        local hookedPrint = function(...)
            pcall(realPrint, ...)
            pcall(consoleOrStatus, "print", formatArgs(...))
        end
        local hookedWarn = function(...)
            if type(realWarn) == "function" then
                pcall(realWarn, ...)
            end
            pcall(consoleOrStatus, "warn", formatArgs(...))
        end
        -- Only errors raised inside a run are captured; an error thrown by
        -- Roblox internals while the window sits idle would just be noise.
        local hookedError = function(message, level)
            if runDepth > 0 then
                pcall(consolePush, "error", formatArgs(message))
            end
            if type(realRbxError) == "function" then
                return realRbxError(message, level)
            end
            error(message, (tonumber(level) or 1) + 1)
        end
        consoleHook = { print = hookedPrint, warn = hookedWarn, error = hookedError }
        local env = getfenv()
        env.print = hookedPrint
        if type(realWarn) == "function" then
            env.warn = hookedWarn
        end
        env.error = hookedError
    end
    local function removeConsoleHook()
        local captured = consoleHook
        if not captured then
            return
        end
        consoleHook = nil
        local env = getfenv()
        if env.print == captured.print then env.print = realPrint end
        if env.warn == captured.warn then env.warn = realWarn end
        if env.error == captured.error then env.error = realRbxError end
    end
    -- unloadInterpreter lives in the chunk, not in this function, so the hook
    -- has to be reachable through the namespace table to be restored.
    NS.removeConsoleHook = removeConsoleHook
    NS.consolePush = consolePush
    NS.consoleClear = function()
        if consoleClear then consoleClear() end
    end
    installConsoleHook()
    execSnippet = function()
        if type(loadstring) ~= "function" then
            setStatus("loadstring is unavailable, so nothing can be executed.", true)
            return
        end
        local source = editor.Text or ""
        local rawAnchor = editor.SelectionStart or -1
        local rawCursor = editor.CursorPosition or -1
        if rawAnchor < 1 and rawCursor < 1 then
            -- Pressing the button takes focus away, and the engine wipes both
            -- values when that happens, so fall back to the last real selection.
            rawAnchor, rawCursor = lastSelection, lastCursor
        end
        local anchor = math.clamp(rawAnchor >= 1 and rawAnchor or 1, 1, #source + 1)
        local cursor = math.clamp(rawCursor >= 1 and rawCursor or 1, 1, #source + 1)
        local from = math.min(anchor, cursor)
        local to = math.max(anchor, cursor)
        local snippet = source:sub(from, to - 1)
        local how = "selection"
        if snippet:find("%S") == nil then
            -- Nothing selected: execute the whole buffer instead of one line, so
            -- Exec never runs less than the file that Run would run.
            snippet = source
            how = "file"
        end
        if snippet:find("%S") == nil then
            setStatus("Nothing to execute: the editor is empty.", true)
            return
        end
        local chunk, compileError = nil, nil
        local function attempt(text)
            local ok, compiled, compileErr = pcall(loadstring, text, "@exec")
            if ok and compiled then
                return compiled
            end
            return nil, (ok and compileErr) or compiled
        end
        if not snippet:find("\n") then
            chunk, compileError = attempt("return (" .. snippet .. ")")
        end
        if not chunk then
            chunk, compileError = attempt(snippet)
        end
        if not chunk then
            setStatus("Compile error: " .. tostring(compileError), true)
            return
        end
        setStatus("Executing " .. how .. " (" .. tostring(#snippet) .. " chars)...")
        consolePush("run", "> exec " .. how .. " (" .. tostring(#snippet) .. " chars)")
        task.spawn(function()
            requireFolder[coroutine.running() or "main"] = requireFolderOf(activePath)
            runDepth = runDepth + 1
            local ran, result = pcall(chunk)
            runDepth = runDepth - 1
            if unloaded then
                return
            end
            if not ran then
                consolePush("error", "exec error: " .. tostring(result))
                setStatus("Exec error: " .. tostring(result), true)
                return
            end
            if result ~= nil then
                if type(result) == "string" and #result > 120 then
                    result = result:sub(1, 117) .. "..."
                end
                consolePush("run", "< " .. tostring(result))
                setStatus("Exec " .. how .. " -> " .. tostring(result))
            else
                setStatus("Exec " .. how .. " finished (" .. tostring(#snippet) .. " chars).")
            end
        end)
    end
    runActive = function()
        if type(loadstring) ~= "function" then
            setStatus("loadstring is unavailable, so this script cannot run.", true)
            return
        end
        local source = editor.Text or ""
        local label = activePath or "untitled.luau"
        local ok, chunk, err = pcall(loadstring, source, "@" .. label)
        if not ok then
            setStatus("Compile error: " .. tostring(chunk), true)
            return
        end
        if not chunk then
            setStatus("Compile error: " .. tostring(err), true)
            return
        end
        setStatus("Running " .. NS.editorPathBase(label) .. "...")
        consolePush("run", "> run " .. NS.editorPathBase(label))
        task.spawn(function()
            requireFolder[coroutine.running() or "main"] = requireFolderOf(label)
            runDepth = runDepth + 1
            local ran, runErr = pcall(chunk)
            runDepth = runDepth - 1
            if unloaded then
                return
            end
            if ran then
                setStatus("Finished " .. NS.editorPathBase(label) .. ".")
            else
                consolePush("error", "runtime error: " .. tostring(runErr))
                setStatus("Runtime error: " .. tostring(runErr), true)
            end
        end)
    end
    -- Editor control table: always available, no debug flag. Any script in the
    -- executor, including the Editor's own Run and Exec chunks, can drive the
    -- editor through getgenv().MASCodeEditor instead of clicking.
    if type(getgenv) == "function" then
        local previousEditorHook = getgenv().MASCodeEditor
        local editorHook = {
            exec = function()
                execSnippet()
            end,
            run = function()
                runActive()
            end,
            refresh = function()
                updateChrome()
                updateSelection()
                updateCaret()
            end,
            setText = function(text)
                editor.Text = text
            end,
            getText = function()
                return editor.Text
            end,
            select = function(anchor, cursor)
                local total = #editor.Text + 1
                editor.CursorPosition = math.clamp(cursor or 1, 1, total)
                editor.SelectionStart = math.clamp(anchor or 1, 1, total)
            end,
            focus = function()
                pcall(function()
                    editor:CaptureFocus()
                end)
            end,
            blur = function()
                pcall(function()
                    editor:ReleaseFocus()
                end)
            end,
        }
        getgenv().MASCodeEditor = editorHook
        local restoreModules = editorModuleRestore
        editorModuleRestore = function()
            if restoreModules then
                restoreModules()
            end
            if getgenv().MASCodeEditor == editorHook then
                getgenv().MASCodeEditor = previousEditorHook
            end
        end
    end
    refreshFileList = function()
        for _, child in ipairs(fileList:GetChildren()) do
            if child:IsA("TextButton") or child.Name == "EditorEmptyRow" then
                child:Destroy()
            end
        end
        pathBox.Text = currentFolder
        local listed = false
        local items = {}
        if type(listfiles) == "function" then
            local ok, result = pcall(listfiles, currentFolder)
            if ok and type(result) == "table" then
                listed = true
                items = result
            else
                setStatus("Could not list " .. currentFolder .. ": " .. tostring(result), true)
            end
        end
        if listed then
            local directories = {}
            local files = {}
            for _, raw in ipairs(items) do
                local name = tostring(raw)
                if name ~= "." and name ~= ".." then
                    local path = editorListedPath(currentFolder, name)
                    -- Some executors (Xeno) return the whole subtree instead of the
                    -- direct children, so keep only entries one level below.
                    local relative = path and editorRelativePath(currentFolder, path)
                    if relative and not relative:find("/", 1, true) then
                        if isFolderPath(path) then
                            table.insert(directories, path)
                        else
                            table.insert(files, path)
                        end
                    end
                end
            end
            table.sort(directories)
            table.sort(files)
            local order = 0
            local function addRow(path, isFolder)
                order += 1
                local name = NS.editorPathBase(path)
                local active = path == activePath
                local selected = path == selectedPath
                local buffer = buffers[path]
                local suffix = buffer and buffer.dirty and "  •" or ""
                local row = make("TextButton", {
                    Text = (isFolder and "▸ " or "   ") .. name .. suffix,
                    AutoButtonColor = false,
                    BackgroundColor3 = active and ELEMENT or (selected and ELEMENT_HOVER or SIDEBAR_BG),
                    BackgroundTransparency = (active or selected) and 0 or 1,
                    BorderSizePixel = 0,
                    Font = isFolder and UI_FONT_BOLD or UI_FONT,
                    TextSize = 10,
                    TextColor3 = active and ACCENT or (isFolder and TEXT or (NS.editorIsTextFile(name) and MUTED or FAINT)),
                    TextXAlignment = Enum.TextXAlignment.Left,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                    Size = UDim2.new(1, -4, 0, 22),
                    LayoutOrder = order,
                    Parent = fileList,
                })
                row.Activated:Connect(function()
                    if isFolder then
                        currentFolder = path
                        selectedPath = path
                        refreshFileList()
                        setStatus("Folder: " .. path)
                    else
                        selectedPath = path
                        openFile(path)
                    end
                end)
                row.MouseEnter:Connect(function()
                    if not active and not selected then
                        row.BackgroundTransparency = 0
                        row.BackgroundColor3 = ELEMENT
                    end
                end)
                row.MouseLeave:Connect(function()
                    if not active and not selected then
                        row.BackgroundTransparency = 1
                    end
                end)
            end
            for _, path in ipairs(directories) do
                addRow(path, true)
            end
            for _, path in ipairs(files) do
                addRow(path, false)
            end
            if order == 0 then
                make("TextLabel", {
                    Name = "EditorEmptyRow",
                    Text = "This folder is empty.",
                    Font = UI_FONT,
                    TextSize = 10,
                    TextColor3 = FAINT,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    BackgroundTransparency = 1,
                    Size = UDim2.new(1, -4, 0, 28),
                    LayoutOrder = 1,
                    Parent = fileList,
                })
            end
        elseif not listed then
            make("TextLabel", {
                Name = "EditorEmptyRow",
                Text = "listfiles is unavailable or this folder cannot be read.",
                Font = UI_FONT,
                TextSize = 10,
                TextColor3 = FAINT,
                TextWrapped = true,
                TextXAlignment = Enum.TextXAlignment.Left,
                BackgroundTransparency = 1,
                Size = UDim2.new(1, -4, 0, 34),
                LayoutOrder = 1,
                Parent = fileList,
            })
        end
    end
    track(editor:GetPropertyChangedSignal("Text"):Connect(function()
        if loadingEditor then
            return
        end
        completion.arm()
        if activePath and buffers[activePath] then
            local buffer = buffers[activePath]
            buffer.text = editor.Text
            buffer.cursor = editor.CursorPosition
            local wasDirty = buffer.dirty
            buffer.dirty = (not buffer.exists) or (buffer.text ~= (buffer.savedText or ""))
            if wasDirty ~= buffer.dirty then
                refreshTabs()
                refreshFileList()
            end
        end
        updateEditorLayout(true)
        updateChrome()
        scheduleHighlight(false)
        task.defer(updateEditorLayout, true)
    end))
    track(editor:GetPropertyChangedSignal("CursorPosition"):Connect(function()
        updateChrome()
    end))
    -- SelectionStart and focus are what the custom highlight and caret follow;
    -- the TextBox itself paints neither of them any more.
    local selectionSignal = editor:GetPropertyChangedSignal("SelectionStart")
    if selectionSignal then
        track(selectionSignal:Connect(function()
            updateSelection()
        end))
    end
    track(editor.Focused:Connect(function()
        updateChrome()
    end))
    track(editor.FocusLost:Connect(function()
        updateCaret()
        updateSelection()
    end))
    track(editorScroll:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
        updateSelection()
    end))
    track(editorScroll:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
        updateEditorLayout()
    end))
    pathBox.FocusLost:Connect(function(enter)
        if enter then
            goToPath()
        end
    end)
    local function fitEditorPanel()
        if unloaded or not panel then
            return
        end
        local page = EditorTab._page
        local pageHeight = page and page.AbsoluteSize.Y or 0
        local height = pageHeight > 200 and math.max(pageHeight - 24, 420) or 600
        if panel.Size.Y.Scale ~= 0 or math.abs(panel.Size.Y.Offset - height) > 0.5 then
            panel.Size = UDim2.new(1, 0, 0, height)
        end
    end
    fitEditorPanel()
    if EditorTab._page then
        track(EditorTab._page:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitEditorPanel))
    end
    local rootOk, rootErr = ensureFolder(EDITOR_ROOT)
    refreshFileList()
    refreshTabs()
    newBuffer(false)
    scheduleHighlight(true)
    if not rootOk then
        setStatus("Could not create " .. EDITOR_ROOT .. ": " .. tostring(rootErr), true)
    end
    -- The editor measures real pixels, so a window resize must re-run layout.
    EditorTab.refreshLayout = function()
        if unloaded then
            return
        end
        fitEditorPanel()
        updateEditorLayout()
        task.defer(function()
            fitEditorPanel()
            updateEditorLayout()
        end)
    end
    ----------------------------------------------------------------
    -- UI style repaint
    ----------------------------------------------------------------
    -- Most editor surfaces take their colour in the constructor, so a style
    -- change walks the panel once and repaints by name. The code layer is
    -- re-tokenised because its token colours come from the palette too.
    local trackedWidgets = {}
    local function remember(widget)
        if widget then
            trackedWidgets[#trackedWidgets + 1] = widget
        end
        return widget
    end
    remember(crumb)
    remember(sidebar)
    remember(editorPane)
    remember(editorScroll)
    remember(fileList)
    remember(breadcrumbFile)
    remember(richSourceWrap)
    remember(richPreviewWrap)
    EditorTab.repaint = function()
        if unloaded or not panel then
            return
        end
        local function paint(widget, key)
            if widget and EditorTheme[key] then
                widget.BackgroundColor3 = EditorTheme[key]
            end
        end
        -- The one backdrop every panel surface sits on (window secondaries).
        for _, widget in ipairs(trackedWidgets) do
            paint(widget, "PanelBg")
        end
        paint(nameWrap, "EditorBg")
        paint(pathWrap, "EditorBg")
        paint(editorPane, "EditorBg")
        paint(editorScroll, "EditorBg")
        paint(infoPane, "EditorBg")
        paint(codeLayer and codeLayer.Parent, "EditorBg")
        paint(richSource and richSource.Parent, "EditorBg")
        paint(richPreview and richPreview.Parent, "EditorBg")
        paint(sidebar, "SidebarBg")
        paint(gutter, "GutterBg")
        paint(crumb, "PanelBg")
        if breadcrumbFile then
            breadcrumbFile.TextColor3 = EditorTheme.Muted
        end
        if gutter then
            gutter.TextColor3 = EditorTheme.LineNumber
        end
        if richPreview then
            richPreview.TextColor3 = EditorTheme.Text
        end
        if richStatus then
            richStatus.TextColor3 = EditorTheme.Faint
        end
        -- Border strokes follow the palette's stroke colour.
        for _, widget in ipairs(trackedWidgets) do
            local line = widget and widget:FindFirstChildOfClass("UIStroke")
            if line then
                line.Color = EditorTheme.Border
            end
        end
        -- Token colours are palette-derived, so repaint the code layer text.
        if codeLayer then
            local source = editor and editor.Text or ""
            if #source > 0 and #source <= HIGHLIGHT_LIMIT then
                setCodeText(syntaxHighlight(source))
            end
        end
        updateEditorLayout()
    end
end
NS.setupEditorTab()
-- ==========================================================================
-- Server tab: inspection of the running HD Admin server plus a command box.
--
-- Every remote called here was shape-checked against a live server before
-- being written, so nothing is inferred from documentation. The reads are
-- rank-independent. The Command box sends through RequestCommand; before a
-- send it reads the local player's rank from RetrieveServerRanks and refuses
-- when the local player holds no rank. A ranked player's command still goes to
-- HD Admin, which checks the command's own required rank on the server and
-- returns quietly when it refuses.
--
-- HDAdminMain is unreachable from an injected script (_G.HDAdminMain is nil),
-- so everything goes through Signals:GetChildren() -> InvokeServer.
-- ==========================================================================
function NS.hdSignals()
    local rs = game:GetService("ReplicatedStorage")
    local client = rs:FindFirstChild("HDAdminClient")
    return client and client:FindFirstChild("Signals") or nil
end
function NS.hdInvoke(name, ...)
    local signals = NS.hdSignals()
    if not signals then
        return nil, "HDAdminClient not loaded"
    end
    local remote = signals:FindFirstChild(name)
    if not remote then
        return nil, "missing remote: " .. tostring(name)
    end
    local ok, result = pcall(function(...)
        return remote:InvokeServer(...)
    end, ...)
    if not ok then
        return nil, tostring(result)
    end
    return result, nil
end
-- Sorted keys, so the panel lists items in a stable order instead of whatever
-- pairs() happens to walk.
function NS.sortedKeys(map)
    local keys = {}
    for key in pairs(map) do
        table.insert(keys, key)
    end
    table.sort(keys, function(a, b)
        return tostring(a) < tostring(b)
    end)
    return keys
end
-- Formats the RetrieveServerRanks list and says whether the local player is ranked.
-- HD Admin returns entry.Player as a Player instance, not a string, so compare it
-- with the local Player object (or its name as a fallback), not with me.Name.
function NS.formatServerRanks(ranks, me)
    local rows, mine = {}, nil
    for _, entry in ipairs(ranks) do
        local name = tostring(entry.Player)
        table.insert(rows, name .. " = " .. tostring(entry.RankId))
        if me and (entry.Player == me or tostring(entry.Player) == me.Name) then
            mine = entry.RankId
        end
    end
    local tail = mine
        and ("\nYou are RankId " .. tostring(mine) .. ".")
        or "\nYou are not ranked here: command sends will be refused."
    return table.concat(rows, "   ") .. tail
end
-- Formats RetrieveRanksInfo, including the PermRanks records the server returns.
function NS.formatRanksInfo(info, sortedKeys)
    local rows = {}
    for _, pair in ipairs(type(info.Ranks) == "table" and info.Ranks or {}) do
        table.insert(rows, tostring(pair[1]) .. " = " .. tostring(pair[2]))
    end
    local permRows = {}
    for _, record in ipairs(type(info.PermRanks) == "table" and info.PermRanks or {}) do
        if type(record) == "table" and not record.RemoveRank then
            table.insert(permRows, tostring(record.UserId or "?") .. " = " .. tostring(record.Rank or "?"))
        end
    end
    local perms = type(info.Permissions) == "table" and sortedKeys(info.Permissions) or {}
    local text = table.concat(rows, "   ") .. "\nPermissions: " .. table.concat(perms, ", ")
    if #permRows > 0 then
        text = text .. "\nPermRanks: " .. table.concat(permRows, "   ")
    end
    return text
end
-- HD Admin reads commands from RequestCommand as one string. The default
-- prefix is ";", so a bare command gets one; "!" toggle text stays as typed.
function NS.normalizeServerCommand(text)
    if type(text) ~= "string" then
        return nil
    end
    local command = string.match(text, "^%s*(.-)%s*$")
    if command == "" then
        return nil
    end
    local first = string.sub(command, 1, 1)
    if first == ";" or first == "!" or first == ":" then
        return command
    end
    return ";" .. command
end
-- Reads the local player's own rank from RetrieveServerRanks. Returns the
-- RankId when the server ranks this player with a rank above 0, or nil plus the
-- reason so callers can refuse to send a command instead of sending it anyway.
function NS.getLocalRank()
    local me = game:GetService("Players").LocalPlayer
    if not me then
        return nil, nil, "no LocalPlayer"
    end
    local ranks, err = NS.hdInvoke("RetrieveServerRanks")
    if type(ranks) ~= "table" then
        return nil, nil, "rank read failed: " .. tostring(err or "no data")
    end
    for _, entry in ipairs(ranks) do
        local player = entry.Player
        local name = typeof(player) == "Instance" and player.Name or tostring(player)
        if player == me or name == me.Name then
            local rankId = tonumber(entry.RankId)
            if rankId and rankId > 0 then
                return rankId, entry.RankType
            end
            return nil, nil, "rank " .. tostring(entry.RankId)
        end
    end
    return nil, nil, "not ranked"
end
function NS.sendServerCommand(text)
    local command = NS.normalizeServerCommand(text)
    if not command then
        return false, "Type a command first."
    end
    local rankId, _, rankReason = NS.getLocalRank()
    if not rankId then
        return false, "Not sent: you do not have the rank to run commands here (" .. tostring(rankReason) .. ")."
    end
    local _, err = NS.hdInvoke("RequestCommand", command)
    if err then
        return false, "Command failed: " .. tostring(err)
    end
    return true, "Sent " .. command .. ". HD Admin does not confirm it; it only runs if your rank allows it."
end
function NS.setupServerTab()
    if not ServerTab or not ServerTab._page then
        return
    end
    local status = ServerTab:CreateLabel("Buttons query the server. The Command box sends HD Admin commands.")
    local rankLine = ServerTab:CreateLabel("Waiting for the first read...")
    local commandStatus = ServerTab:CreateLabel("Command box: type a command and press Enter, or press Send command. Nothing is sent when you have no rank here; HD Admin still checks each command's rank.")
    local commandBox
    local function sendCommand(text)
        local ok, message = NS.sendServerCommand(text)
        commandStatus:Set(message)
        if ok and commandBox then
            commandBox:Set("")
        end
    end
    commandBox = ServerTab:CreateTextbox({
        Name = "Server command",
        Placeholder = ";speed me 100",
        MinWidth = 140,
        MaxWidth = 320,
    })
    -- CreateTextbox only runs its Callback on any focus loss, so Enter is wired
    -- here with its enterPressed flag. This keeps Send command from sending twice.
    local commandInput = commandBox.Instance:FindFirstChildWhichIsA("TextBox", true)
    if commandInput then
        commandInput.FocusLost:Connect(function(enterPressed)
            if enterPressed then
                sendCommand(commandInput.Text)
            end
        end)
    end
    ServerTab:CreateButton({ Name = "Send command", Callback = function()
        sendCommand(commandBox:Get())
    end })
    ServerTab:CreateButton({ Name = "Refresh server info", Callback = function()
        local signals = NS.hdSignals()
        if not signals then
            status:Set("HDAdminClient is not in ReplicatedStorage, so there is no HD Admin server in this game.")
            return
        end
        local general, generalErr = NS.hdInvoke("SSGeneral", { Mode = "Retrieve" })
        if type(general) ~= "table" then
            status:Set("SSGeneral failed: " .. tostring(generalErr or "no data"))
            return
        end
        status:Set(string.format(
            "%s  -  %s  -  access %s\n%s",
            tostring(general.serverName),
            tostring(general.serverCategory),
            tostring(general.serverAccess),
            tostring(general.serverDescription)
        ))
    end })
    -- Ranks: the ladder comes from the server, not from any wiki table.
    ServerTab:CreateButton({ Name = "Read rank ladder", Callback = function()
        local info, err = NS.hdInvoke("RetrieveRanksInfo")
        if type(info) ~= "table" or type(info.Ranks) ~= "table" then
            rankLine:Set("RetrieveRanksInfo failed: " .. tostring(err or "no data"))
            return
        end
        rankLine:Set(NS.formatRanksInfo(info, NS.sortedKeys))
    end })
    ServerTab:CreateButton({ Name = "Who is ranked here", Callback = function()
        local ranks, err = NS.hdInvoke("RetrieveServerRanks")
        if type(ranks) ~= "table" then
            rankLine:Set("RetrieveServerRanks failed: " .. tostring(err or "no data"))
            return
        end
        if #ranks == 0 then
            rankLine:Set("Nobody is ranked in this server.")
            return
        end
        local me = game:GetService("Players").LocalPlayer
        rankLine:Set(NS.formatServerRanks(ranks, me))
    end })
    ServerTab:CreateButton({ Name = "Count tools, saves and lighting", Callback = function()
        local function countOf(map)
            if type(map) ~= "table" then return "n/a" end
            local n = 0
            for _ in pairs(map) do n = n + 1 end
            return tostring(n)
        end
        local tools = NS.hdInvoke("SSTools", { Mode = "Retrieve" })
        local saves = NS.hdInvoke("SSGlobalSaves", { Mode = "Retrieve" })
        local lighting = NS.hdInvoke("SSLighting", { Mode = "Retrieve" })
        status:Set(string.format(
            "tools %s   global saves %s   lighting properties %s",
            countOf(tools), countOf(saves), countOf(lighting)
        ))
    end })
    ServerTab:CreateLabel("The Command box checks your rank from RetrieveServerRanks and does not send when you have no rank here. A ranked player's command goes through HD Admin's RequestCommand; the server still checks the command's own rank and returns quietly when it refuses, so success is not confirmed here.")
end
NS.setupServerTab()
-- ==========================================================================
-- Players tab: everyone in this server, with HD Admin rank, account age,
-- live distance and health, plus Teleport and Copy info. Ranks come from
-- RetrieveServerRanks and RetrieveRanksInfo when the server runs HD Admin.
-- ==========================================================================
NS.players = NS.players or {
    page = nil,
    rows = {},
    rankMap = {},
    rankAt = 0,
    polling = false,
    listKey = "",
    query = "",
    summaryLabel = nil,
    statusLabel = nil,
    searchBox = nil,
}
function NS.playersStatus(text)
    local p = NS.players
    if p.statusLabel then
        p.statusLabel:Set(tostring(text))
    end
end
function NS.playersSort()
    local Players = game:GetService("Players")
    local me = Players.LocalPlayer
    local list = Players:GetPlayers()
    table.sort(list, function(a, b)
        if a == me or b == me then
            return a == me and b ~= me
        end
        local pa = NS.players.rankMap[string.lower(a.Name)]
        local pb = NS.players.rankMap[string.lower(b.Name)]
        local ra = pa and pa.id or 0
        local rb = pb and pb.id or 0
        if ra ~= rb then
            return ra > rb
        end
        return string.lower(a.DisplayName) < string.lower(b.DisplayName)
    end)
    return list
end
function NS.playersRefresh(withRanks)
    local p = NS.players
    if withRanks then
        p.rankAt = os.clock()
        local map = {}
        local ok, ranks = pcall(NS.hdInvoke, "RetrieveServerRanks")
        if ok and type(ranks) == "table" then
            local ladder = {}
            local okInfo, info = pcall(NS.hdInvoke, "RetrieveRanksInfo")
            if okInfo and type(info) == "table" and type(info.Ranks) == "table" then
                for _, pair in ipairs(info.Ranks) do
                    local id = tonumber(pair[1])
                    if id then
                        ladder[id] = tostring(pair[2])
                    end
                end
            end
            for _, entry in ipairs(ranks) do
                local plr = entry.Player
                local name = typeof(plr) == "Instance" and plr.Name or tostring(plr)
                local rankId = tonumber(entry.RankId) or 0
                map[string.lower(name)] = {
                    id = rankId,
                    name = ladder[rankId] or ("Rank " .. tostring(rankId)),
                }
            end
        end
        p.rankMap = map
    end
    NS.playersRender()
end
function NS.playersLive()
    local p = NS.players
    local Players = game:GetService("Players")
    local me = Players.LocalPlayer
    local myChar = me and me.Character
    local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
    local myPos = myRoot and myRoot.Position
    for _, row in ipairs(p.rows) do
        if row.Instance.Visible and row.player then
            local char = row.player.Character
            local root = char and char:FindFirstChild("HumanoidRootPart")
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            local dist = "no character"
            if root and myPos then
                dist = tostring(math.floor((root.Position - myPos).Magnitude + 0.5)) .. " studs away"
            end
            local hp = "-"
            if hum then
                hp = string.format("%d/%d HP", math.floor(hum.Health), math.floor(hum.MaxHealth))
            end
            row.liveLabel.Text = dist .. "  -  " .. hp
        end
    end
end
function NS.playersTeleport(pl)
    local Players = game:GetService("Players")
    local me = Players.LocalPlayer
    if pl == me then
        NS.playersStatus("That is you.")
        return
    end
    local myChar = me and me.Character
    local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
    if not myRoot then
        NS.playersStatus("You have no character to teleport.")
        return
    end
    local char = pl.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if not root then
        NS.playersStatus(tostring(pl.DisplayName) .. " has no character right now.")
        return
    end
    local ok, err = pcall(function()
        myRoot.CFrame = root.CFrame * CFrame.new(0, 0, 4)
    end)
    if ok then
        NS.playersStatus("Teleported to " .. tostring(pl.DisplayName) .. ".")
    else
        NS.playersStatus("Teleport failed: " .. tostring(err))
    end
end
function NS.playersCopy(pl)
    if type(setclipboard) ~= "function" then
        NS.playersStatus("Clipboard is not available in this executor.")
        return
    end
    local text = string.format("%s (@%s)  user ID %s", tostring(pl.DisplayName), tostring(pl.Name), tostring(pl.UserId))
    local ok, err = pcall(setclipboard, text)
    if ok then
        NS.playersStatus("Copied info for " .. tostring(pl.DisplayName) .. ".")
    else
        NS.playersStatus("Copy failed: " .. tostring(err))
    end
end
function NS.playersMakeRow(index)
    local theme = presenceTheme()
    local card = presencePart("Frame", {
        Name = "PlayerCard", BackgroundColor3 = theme.Element, BorderSizePixel = 0,
        Size = UDim2.new(1, 0, 0, 114), LayoutOrder = 100 + index,
    }, NS.players.page)
    card:SetAttribute("ElementColor", "Element")
    card:SetAttribute("StrokeColor", "Stroke")
    presencePart("UICorner", { CornerRadius = UDim.new(0, 10) }, card)
    presencePart("UIStroke", { Color = theme.Stroke, Transparency = 0.45, Thickness = 1.5 }, card)
    local nameLabel = presencePart("TextLabel", {
        BackgroundTransparency = 1, Text = "-", FontFace = presenceFontBold,
        TextColor3 = theme.Text, TextSize = 18, TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Center, TextTruncate = Enum.TextTruncate.AtEnd,
        Position = UDim2.new(0, 14, 0, 8), Size = UDim2.new(1, -190, 0, 24),
    }, card)
    nameLabel:SetAttribute("TextColor", "Text")
    local badge = presencePart("TextLabel", {
        BackgroundTransparency = 1, Text = "", FontFace = presenceFontBold,
        TextColor3 = theme.SubText, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Right,
        TextYAlignment = Enum.TextYAlignment.Center, TextTruncate = Enum.TextTruncate.AtEnd,
        AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 10),
        Size = UDim2.new(0, 170, 0, 20),
    }, card)
    local subLabel = presencePart("TextLabel", {
        BackgroundTransparency = 1, Text = "", FontFace = presenceFont,
        TextColor3 = theme.SubText, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Center, TextTruncate = Enum.TextTruncate.AtEnd,
        Position = UDim2.new(0, 14, 0, 31), Size = UDim2.new(1, -28, 0, 18),
    }, card)
    subLabel:SetAttribute("TextColor", "SubText")
    local liveLabel = presencePart("TextLabel", {
        BackgroundTransparency = 1, Text = "", FontFace = presenceFontBold,
        TextColor3 = theme.Accent, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Center, TextTruncate = Enum.TextTruncate.AtEnd,
        Position = UDim2.new(0, 14, 0, 50), Size = UDim2.new(1, -28, 0, 18),
    }, card)
    liveLabel:SetAttribute("TextColor", "Accent")
    local function smallButton(text, x, width)
        local btn = presencePart("TextButton", {
            Text = "", AutoButtonColor = false, BackgroundColor3 = theme.Element, BorderSizePixel = 0,
            Position = UDim2.new(0, x, 0, 76), Size = UDim2.new(0, width, 0, 30),
        }, card)
        btn:SetAttribute("ElementColor", "Element")
        presencePart("UICorner", { CornerRadius = UDim.new(0, 7) }, btn)
        local lbl = presencePart("TextLabel", {
            BackgroundTransparency = 1, Text = text, FontFace = presenceFontBold,
            TextColor3 = theme.Text, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Center,
            TextYAlignment = Enum.TextYAlignment.Center, Size = UDim2.new(1, 0, 1, 0),
        }, btn)
        lbl:SetAttribute("TextColor", "Text")
        if presenceHoverButton then
            presenceHoverButton(btn)
        end
        return btn
    end
    local row = {
        Instance = card,
        nameLabel = nameLabel,
        badge = badge,
        subLabel = subLabel,
        liveLabel = liveLabel,
        player = nil,
    }
    local tpBtn = smallButton("Teleport", 14, 108)
    tpBtn.Activated:Connect(function()
        if row.player then
            NS.playersTeleport(row.player)
        end
    end)
    local copyBtn = smallButton("Copy info", 128, 108)
    copyBtn.Activated:Connect(function()
        if row.player then
            NS.playersCopy(row.player)
        end
    end)
    return row
end
function NS.playersRender()
    local p = NS.players
    if not p.page then
        return
    end
    local Players = game:GetService("Players")
    local me = Players.LocalPlayer
    local theme = presenceTheme()
    local list = NS.playersSort()
    local shown = 0
    local ranked = 0
    local total = #list
    for _, pl in ipairs(list) do
        local rank = p.rankMap[string.lower(pl.Name)]
        local rankedHere = rank ~= nil and rank.id > 0
        if rankedHere then
            ranked = ranked + 1
        end
        local hay = string.lower(tostring(pl.Name) .. " " .. tostring(pl.DisplayName) .. " " .. tostring(pl.UserId))
        if p.query == "" or string.find(hay, p.query, 1, true) then
            shown = shown + 1
            local row = p.rows[shown]
            if not row then
                row = NS.playersMakeRow(shown)
                p.rows[shown] = row
            end
            row.Instance.Visible = true
            row.player = pl
            row.nameLabel.Text = tostring(pl.DisplayName) .. (pl == me and "  (you)" or "")
            if rankedHere then
                row.badge.Text = string.format("%s  (%d)", rank.name, rank.id)
                row.badge.TextColor3 = theme.Accent
            else
                row.badge.Text = "No rank"
                row.badge.TextColor3 = theme.SubText
            end
            local days = tonumber(pl.AccountAge) or 0
            row.subLabel.Text = "@" .. tostring(pl.Name) .. "  -  user ID " .. tostring(pl.UserId)
                .. "  -  account age " .. tostring(days) .. " days"
        end
    end
    for index = shown + 1, #p.rows do
        p.rows[index].Instance.Visible = false
        p.rows[index].player = nil
    end
    if p.summaryLabel then
        p.summaryLabel.Text = string.format(
            "%d player%s in this server  -  %d ranked  -  showing %d",
            total, total == 1 and "" or "s", ranked, shown
        )
    end
    NS.playersLive()
end
function NS.setupPlayersTab()
    if not PlayersTab or not PlayersTab._page then
        return
    end
    local p = NS.players
    p.page = PlayersTab._page
    local theme = presenceTheme()
    local summary = presencePart("TextLabel", {
        BackgroundTransparency = 1, Text = "Reading players...", FontFace = presenceFontBold,
        TextColor3 = theme.Text, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left,
        TextWrapped = true, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
        LayoutOrder = 10,
    }, p.page)
    summary:SetAttribute("TextColor", "Text")
    p.summaryLabel = summary
    local searchRow = presencePart("Frame", {
        Name = "PlayersSearch", BackgroundColor3 = theme.Secondary, BorderSizePixel = 0,
        Size = UDim2.new(1, 0, 0, 40), LayoutOrder = 20,
    }, p.page)
    searchRow:SetAttribute("ElementColor", "Secondary")
    searchRow:SetAttribute("StrokeColor", "Stroke")
    presencePart("UICorner", { CornerRadius = UDim.new(0, 8) }, searchRow)
    presencePart("UIStroke", { Color = theme.Stroke, Transparency = 0.7, Thickness = 1 }, searchRow)
    local box = presencePart("TextBox", {
        BackgroundColor3 = theme.Element, BorderSizePixel = 0, ClearTextOnFocus = false,
        FontFace = presenceFont, Text = "", PlaceholderText = "Search players: name, @username, user id...",
        PlaceholderColor3 = theme.SubText, TextColor3 = theme.Text, TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Left,
        Position = UDim2.new(0, 8, 0, 5), Size = UDim2.new(1, -174, 0, 30),
    }, searchRow)
    box:SetAttribute("ElementColor", "Element")
    box:SetAttribute("TextColor", "Text")
    presencePart("UICorner", { CornerRadius = UDim.new(0, 6) }, box)
    presencePart("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, box)
    p.searchBox = box
    box:GetPropertyChangedSignal("Text"):Connect(function()
        p.query = string.lower(box.Text or "")
        NS.playersRender()
    end)
    local refreshBtn = presencePart("TextButton", {
        Text = "", AutoButtonColor = false, BackgroundColor3 = theme.Element, BorderSizePixel = 0,
        AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -70, 0.5, 0), Size = UDim2.new(0, 78, 0, 30),
    }, searchRow)
    refreshBtn:SetAttribute("ElementColor", "Element")
    presencePart("UICorner", { CornerRadius = UDim.new(0, 6) }, refreshBtn)
    local refreshLabel = presencePart("TextLabel", {
        BackgroundTransparency = 1, Text = "Refresh", FontFace = presenceFontBold,
        TextColor3 = theme.Text, TextSize = 13, Size = UDim2.new(1, 0, 1, 0),
    }, refreshBtn)
    refreshLabel:SetAttribute("TextColor", "Text")
    if presenceHoverButton then
        presenceHoverButton(refreshBtn)
    end
    refreshBtn.Activated:Connect(function()
        if not p.polling then
            p.polling = true
            task.spawn(function()
                pcall(NS.playersRefresh, true)
                p.polling = false
            end)
        end
    end)
    local clearBtn = presencePart("TextButton", {
        Text = "", AutoButtonColor = false, BackgroundColor3 = theme.Element, BorderSizePixel = 0,
        AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.new(0, 56, 0, 30),
    }, searchRow)
    clearBtn:SetAttribute("ElementColor", "Element")
    presencePart("UICorner", { CornerRadius = UDim.new(0, 6) }, clearBtn)
    local clearLabel = presencePart("TextLabel", {
        BackgroundTransparency = 1, Text = "Clear", FontFace = presenceFontBold,
        TextColor3 = theme.Text, TextSize = 13, Size = UDim2.new(1, 0, 1, 0),
    }, clearBtn)
    clearLabel:SetAttribute("TextColor", "Text")
    if presenceHoverButton then
        presenceHoverButton(clearBtn)
    end
    clearBtn.Activated:Connect(function()
        box.Text = ""
    end)
    local status = presencePart("TextLabel", {
        BackgroundTransparency = 1, Text = "Teleport moves your character next to the player. Copy info copies name, @username and user ID.",
        FontFace = presenceFont, TextColor3 = theme.SubText, TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true,
        Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 30,
    }, p.page)
    status:SetAttribute("TextColor", "SubText")
    p.statusLabel = status
    local Players = game:GetService("Players")
    track(Players.PlayerAdded:Connect(function()
        NS.players.listKey = ""
    end))
    track(Players.PlayerRemoving:Connect(function()
        NS.players.listKey = ""
    end))
    NS.playersRefresh(false)
    if not p.polling then
        p.polling = true
        task.spawn(function()
            pcall(NS.playersRefresh, true)
            p.polling = false
        end)
    end
    task.spawn(function()
        while not unloaded do
            task.wait(1)
            local state = NS.players
            if not unloaded and PlayersTab and PlayersTab._wrap and PlayersTab._wrap.Visible then
                local list = Players:GetPlayers()
                local key = tostring(#list)
                for _, pl in ipairs(list) do
                    key = key .. "|" .. tostring(pl.UserId)
                end
                if key ~= state.listKey then
                    state.listKey = key
                    NS.playersRender()
                else
                    NS.playersLive()
                end
                if not state.polling and os.clock() - state.rankAt > 15 then
                    state.polling = true
                    task.spawn(function()
                        pcall(NS.playersRefresh, true)
                        NS.players.polling = false
                    end)
                end
            end
        end
    end)
end
NS.setupPlayersTab()
-- ==========================================================================
-- Crashing tab: one button, enabled only when the local player holds btools
-- (Building Tools) or has a HD Admin rank of Admin or higher. The rank comes
-- from RetrieveServerRanks, and the Admin threshold comes from the server's
-- ladder in RetrieveRanksInfo (fallback 5). Pressing it selects all parts
-- and then duplicates them (each new part is a copy of an existing part),
-- repeating until the target part amount (the "Target part amount" slider,
-- default 100000) is reached. New parts are parented to the folder the
-- source parts are in, so they spawn where the originals are. Only parts
-- are duplicated; the logic blocks' physical I/O nodes and wires are
-- left alone. The parts per second box paces the duplicates.
-- ==========================================================================
local CRASH_PART_TOTAL = 100000
local CRASH_PART_SIZE = Vector3.new(2048, 2048, 2048)
local CRASH_DEFAULT_RATE = 200
function NS.hasBTools()
    local lp = game:GetService("Players").LocalPlayer
    if not lp then
        return false
    end
    local function looksLikeBTools(item)
        if not item or not item.IsA then
            return false
        end
        -- Classic building tools are HopperBins (Move, Copy, Delete).
        if item:IsA("HopperBin") then
            return true
        end
        if not item:IsA("Tool") then
            return false
        end
        -- Lower-case and drop spaces and punctuation so "Building Tools",
        -- "BuildingTools", "Building Tools by F3X" and "B-Tools" all match.
        local compact = string.gsub(string.lower(tostring(item.Name)), "[^%w]", "")
        return string.find(compact, "btool", 1, true) ~= nil
            or string.find(compact, "buildtool", 1, true) ~= nil
            or string.find(compact, "buildingtool", 1, true) ~= nil
            or string.find(compact, "f3x", 1, true) ~= nil
    end
    local function contains(container)
        if not container then
            return false
        end
        for _, item in ipairs(container:GetChildren()) do
            if looksLikeBTools(item) then
                return true
            end
            -- Some games wrap the tools in a folder or model inside the backpack.
            for _, child in ipairs(item:GetChildren()) do
                if looksLikeBTools(child) then
                    return true
                end
            end
        end
        return false
    end
    return contains(lp.Character)
        or contains(lp:FindFirstChild("Backpack"))
        or contains(lp:FindFirstChildOfClass("Backpack"))
end
-- Reads the Admin rank id from the server's own ladder so a different ladder
-- still gates at Admin. Falls back to the verified live value 5.
function NS.adminRankId()
    local info = NS.hdInvoke("RetrieveRanksInfo")
    if type(info) == "table" and type(info.Ranks) == "table" then
        for _, pair in ipairs(info.Ranks) do
            if type(pair) == "table" and string.lower(tostring(pair[2])) == "admin" then
                local id = tonumber(pair[1])
                if id then
                    return id
                end
            end
        end
    end
    return 5
end
function NS.hasBuildAccess()
    if NS.hasBTools() then
        return true, "btools"
    end
    local rankId, _, rankReason = NS.getLocalRank()
    if not rankId then
        return false, "no btools and no rank here (" .. tostring(rankReason) .. ")"
    end
    local needed = NS.adminRankId()
    if rankId >= needed then
        return true, "rank " .. tostring(rankId)
    end
    return false, "rank " .. tostring(rankId) .. " is below Admin (" .. tostring(needed) .. ")"
end
-- Collects every part under the Workspace.
function NS.collectParts()
    local found = {}
    local function walk(instance)
        if instance:IsA("BasePart") then
            found[#found + 1] = instance
        end
        for _, child in ipairs(instance:GetChildren()) do
            walk(child)
        end
    end
    local ws = workspace
    if ws then
        walk(ws)
    end
    return found
end
function NS.runCrash(target, rate, onProgress)
    local total = tonumber(target) or CRASH_PART_TOTAL
    if total ~= total or total <= 0 then
        total = CRASH_PART_TOTAL
    end
    local r = tonumber(rate) or CRASH_DEFAULT_RATE
    if r ~= r or r <= 0 then
        r = CRASH_DEFAULT_RATE
    end
    local sources = NS.collectParts()
    local parts = {}
    local count = 0
    for _, source in ipairs(sources) do
        parts[#parts + 1] = source
        count = count + 1
    end
    local startedAt = os.clock()
    local lastReport = startedAt
    while count < total do
        local elapsed = os.clock() - startedAt
        local want
        if #sources > 0 then
            want = math.min(total, #sources + math.floor(elapsed * r))
        else
            want = math.min(total, math.floor(elapsed * r))
        end
        local make = want - count
        for _ = 1, make do
            local copy
            if #sources > 0 then
                local source = sources[((count - 1) % #sources) + 1]
                copy = source:Clone()
                copy.Parent = source.Parent
            else
                copy = Instance.new("Part")
                copy.Parent = workspace
            end
            parts[#parts + 1] = copy
            count = count + 1
        end
        local now = os.clock()
        if count >= total or (now - lastReport >= 0.25) then
            lastReport = now
            if onProgress then
                pcall(onProgress, count, total)
            end
        end
        if count < total then
            task.wait(0.05)
        end
    end
    for _, part in ipairs(parts) do
        part.Size = CRASH_PART_SIZE
    end
    return count
end
function NS.setupCrashTab()
    if not CrashTab or not CrashTab._page then
        return
    end
    local status = CrashTab:CreateLabel("Checking access...")
    local rateBox = CrashTab:CreateTextbox({
        Name = "Parts per second",
        Placeholder = tostring(CRASH_DEFAULT_RATE),
        Default = tostring(CRASH_DEFAULT_RATE),
        MinWidth = 60,
        MaxWidth = 120,
    })
    local target = CRASH_PART_TOTAL
    CrashTab:CreateSlider({
        Name = "Target part amount",
        Min = 1,
        Max = 1000000,
        Increment = 1000,
        Default = target,
        Callback = function(value)
            target = value
        end,
    })
    local crashRunning = false
    local confirmUntil = 0
    local button
    local function refresh()
        local allowed, reason = NS.hasBuildAccess()
        button.Instance.Active = allowed
        local label = button.Instance:FindFirstChildWhichIsA("TextLabel")
        if label then
            label.TextColor3 = allowed and Color3.fromRGB(235, 239, 247) or Color3.fromRGB(122, 133, 152)
        end
        if not crashRunning then
            if allowed then
                status:Set("Enabled (" .. tostring(reason) .. "). Press the button to duplicate all parts until the target part amount is reached.")
            else
                status:Set("Disabled: " .. tostring(reason) .. ". Needs btools or Admin rank or higher.")
            end
        end
        return allowed, reason
    end
    button = CrashTab:CreateButton({ Name = "Crash server", Callback = function()
        if crashRunning then
            return
        end
        local allowed, reason = NS.hasBuildAccess()
        if not allowed then
            refresh()
            return
        end
        if os.clock() > confirmUntil then
            confirmUntil = os.clock() + 5
            status:Set("Press the button again within 5 seconds to confirm the crash run.")
            return
        end
        confirmUntil = 0
        local rate = tonumber(rateBox:Get())
        if not rate or rate ~= rate or rate <= 0 then
            status:Set("Parts per second must be a positive number, for example 200.")
            return
        end
        crashRunning = true
        status:Set(("Duplicating parts to %d at %s per second (%s)..."):format(target, tostring(rate), tostring(reason)))
        local ok, err = pcall(NS.runCrash, target, rate, function(created)
            status:Set(("Duplicating parts: %d / %d..."):format(created, target))
        end)
        crashRunning = false
        if ok then
            status:Set(("Done: %d parts, each sized 2048x2048x2048."):format(target))
        else
            NS.lastError = tostring(err)
            status:Set("Stopped: " .. tostring(err))
        end
    end })
    CrashTab:CreateLabel("The button is enabled only when you hold btools (Building Tools) or your HD Admin rank is Admin or higher. It selects all parts and duplicates them (each new part is a copy of an existing part), repeating until the target part amount is reached; new parts are parented to the folder the source parts are in. Only parts are duplicated; the logic blocks' physical I/O nodes and wires are left alone. The parts per second box paces the duplicates.")
    CrashTab._wrap:GetPropertyChangedSignal("Visible"):Connect(function()
        if CrashTab._wrap.Visible then
            task.spawn(refresh)
        end
    end)
    task.spawn(refresh)
end
NS.setupCrashTab()
-- ==========================================================================
-- Rich Text tab: a Roblox RichText source box with a live preview beside it.
-- The box keeps the markup as plain text (everything stays selectable and
-- editable) and the label next to it renders it, so tags can be tweaked while
-- watching the result. A tag walker reports unbalanced or unknown tags so the
-- preview never quietly disagrees with what a real label would draw.
-- ==========================================================================
local RICH_TEXT = getgenv().MAS_RichText or {}
RICH_TEXT.PRESETS = {
    {
        name = "Welcome",
        text = '<font color="#82AAFF" size="20" weight="bold">Rich text preview</font>\n'
            .. '<font color="#9AA7B8" size="13">Type markup on the left; it renders here as you go.</font>\n\n'
            .. '<b>bold</b>   <i>italic</i>   <u>underline</u>   <s>strike</s>\n'
            .. '<font color="#FFCB6B">named colours</font>, '
            .. '<font color="rgb(120, 220, 255)">rgb() colours</font> and '
            .. '<stroke color="#FF7667" thickness="2">outlined text</stroke>.\n'
            .. '<smallcaps>small caps</smallcaps>, <uppercase>uppercase</uppercase>, '
            .. '<font family="Code">another family</font>\n'
            .. 'A line break is <br />, and &amp; &lt; &gt; need escaping.',
    },
    {
        name = "Billboard sign",
        text = '<font color="#FFD166" size="26" weight="bold" family="GothamBold">NOTICE</font>\n'
            .. '<font size="16" color="#EFEFEF">Build zone ahead.</font>\n'
            .. '<font size="14" color="#8FB8D8">Please keep this area clear of your tower.</font>',
    },
    {
        name = "Stroke title",
        text = '<font size="34" family="LuckiestGuy"><stroke color="#2B1B4A" thickness="3" transparency="0.1">Build battle starting</stroke></font>',
    },
    {
        name = "Scoreboard",
        text = '<font size="18" weight="bold">Team A   <font color="#3DDC84">12</font></font>\n'
            .. '<font size="18" weight="bold">Team B   <font color="#FF6B6B">9</font></font>\n'
            .. '<font size="12" color="#9AA7B8">Round 3 of 5</font>',
    },
    {
        name = "Warning",
        text = '<font color="#FF6B6B" weight="bold">Warning</font>\n'
            .. '<font size="13" color="#FFD9A0">This part is inside the build zone.</font>',
    },
}
RICH_TEXT.COLORS = {
    { label = "white", hex = "#FFFFFF" },
    { label = "grey", hex = "#9AA7B8" },
    { label = "red", hex = "#FF6B6B" },
    { label = "orange", hex = "#FFA53D" },
    { label = "yellow", hex = "#FFD166" },
    { label = "green", hex = "#3DDC84" },
    { label = "blue", hex = "#82AAFF" },
    { label = "purple", hex = "#C792EA" },
}
RICH_TEXT.FONTS = { "Gotham", "GothamBold", "GothamBlack", "Jura", "Roboto", "RobotoMono", "Code", "Ubuntu", "Oswald", "Nunito", "SourceSans", "Creepster", "LuckiestGuy", "Bangers", "FredokaOne", "PermanentMarker" }
RICH_TEXT.TAGS = { "font", "b", "i", "u", "s", "stroke", "smallcaps", "uppercase", "br" }
getgenv().MAS_RichText = RICH_TEXT
local rtOk, rtErr = pcall(function()
    local page = RichTextTab and RichTextTab._page
    if page then
    -- RT holds palette *slots*, not colours: reskin() refills it from VLib.Theme
    -- and repaints the panel. It has to be defined above rmake, because the first
    -- element is created before any of the panel's own locals exist.
    local RT = {}
    local theme = VLib.Theme
    local function reskin()
        theme = VLib.Theme or theme
        RT.PANEL_BG = theme.Background
        RT.EDITOR_BG = theme.Secondary
        RT.BORDER = theme.Stroke
        RT.TEXT = theme.Text
        RT.MUTED = theme.SubText
        RT.FAINT = Color3.fromRGB(122, 133, 152)
        RT.ACCENT = theme.Accent
    end
    RT.ERROR_COLOR = Color3.fromRGB(255, 118, 118)
    RT.WARN_COLOR = Color3.fromRGB(255, 184, 107)
    RT.OK_COLOR = Color3.fromRGB(140, 220, 160)
    reskin()
    styleRepaints[#styleRepaints + 1] = reskin
    local function rmake(class, props)
        local inst = Instance.new(class)
        local parent
        for key, value in pairs(props) do
            if key == "Parent" then
                parent = value
            else
                inst[key] = value
            end
        end
        if parent then
            inst.Parent = parent
        end
        return inst
    end
    local function rround(inst, radius)
        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(0, radius or 5)
        corner.Parent = inst
    end
    local function routline(inst, color, transparency)
        local line = Instance.new("UIStroke")
        line.Color = color
        line.Thickness = 1
        line.Transparency = transparency or 0.6
        line.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
        line.Parent = inst
        return line
    end
    local CODE_FONT = Enum.Font.Code
    local UI_FONT = Enum.Font.Gotham
    local UI_FONT_BOLD = Enum.Font.GothamSemibold
    local function makeButton(parent, text, callback, accent)
        local button = rmake("TextButton", {
            Text = text or "",
            AutoButtonColor = false,
            BackgroundColor3 = accent and RT.ACCENT or theme.Element,
            BorderSizePixel = 0,
            Font = UI_FONT,
            TextSize = 12,
            TextColor3 = accent and theme.AccentText or RT.TEXT,
            Parent = parent,
        })
        rround(button, 4)
        button.MouseEnter:Connect(function()
            button.BackgroundColor3 = accent and RT.ACCENT or (theme.ElementHover or RT.FAINT)
        end)
        button.MouseLeave:Connect(function()
            button.BackgroundColor3 = accent and RT.ACCENT or theme.Element
        end)
        button.Activated:Connect(function()
            if callback then
                task.spawn(callback)
            end
        end)
        return button
    end
    RichTextTab._order = (RichTextTab._order or 0) + 1
    local panel = rmake("Frame", {
        Name = "MAS_RichText",
        Size = UDim2.new(1, 0, 0, 600),
        BackgroundColor3 = RT.PANEL_BG,
        BorderSizePixel = 0,
        ClipsDescendants = true,
        LayoutOrder = RichTextTab._order,
        Parent = page,
    })
    rround(panel, 6)
    routline(panel, RT.BORDER, 0.55)
    ----------------------------------------------------------------
    -- Header: status + tools
    ----------------------------------------------------------------
    local header = rmake("Frame", {
        Size = UDim2.new(1, 0, 0, 48),
        BackgroundColor3 = theme.Secondary,
        BorderSizePixel = 0,
        Parent = panel,
    })
    rmake("TextLabel", {
        Text = "Rich text preview and editor",
        Font = UI_FONT_BOLD,
        TextSize = 13,
        TextColor3 = RT.TEXT,
        TextXAlignment = Enum.TextXAlignment.Left,
        BackgroundTransparency = 1,
        Position = UDim2.new(0, 12, 0, 7),
        Size = UDim2.new(1, -270, 0, 17),
        Parent = header,
    })
    local statusLabel = rmake("TextLabel", {
        Text = "",
        Font = UI_FONT,
        TextSize = 11,
        TextColor3 = RT.MUTED,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        BackgroundTransparency = 1,
        Position = UDim2.new(0, 12, 0, 27),
        Size = UDim2.new(1, -270, 0, 15),
        Parent = header,
    })
    local presetList = rmake("ScrollingFrame", {
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Position = UDim2.new(0, 10, 0, 54),
        Size = UDim2.new(1, -20, 0, 30),
        CanvasSize = UDim2.new(),
        AutomaticCanvasSize = Enum.AutomaticSize.X,
        ScrollingDirection = Enum.ScrollingDirection.X,
        ScrollBarThickness = 0,
        ClipsDescendants = true,
        Parent = panel,
    })
    rmake("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal,
        VerticalAlignment = Enum.VerticalAlignment.Center,
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 4),
        Parent = presetList,
    })
    local copyButton, pasteButton, saveButton, clearButton
    ----------------------------------------------------------------
    -- Body: source | preview
    ----------------------------------------------------------------
    local body = rmake("Frame", {
        Position = UDim2.new(0, 0, 0, 196),
        Size = UDim2.new(1, 0, 1, -206),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Parent = panel,
    })
    local sourceWrap = rmake("Frame", {
        BackgroundColor3 = RT.EDITOR_BG,
        BorderSizePixel = 0,
        Position = UDim2.new(0, 10, 0, 10),
        Size = UDim2.new(0.5, -15, 1, -20),
        Parent = body,
    })
    rround(sourceWrap, 5)
    routline(sourceWrap, RT.BORDER, 0.5)
    local sourceBox = rmake("TextBox", {
        Name = "RichSource",
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Text = "",
        PlaceholderText = "Type or paste Roblox RichText markup here.",
        PlaceholderColor3 = RT.MUTED,
        ClearTextOnFocus = false,
        MultiLine = true,
        TextWrapped = true,
        RichText = false,
        Font = CODE_FONT,
        TextSize = 13,
        TextColor3 = RT.TEXT,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Top,
        Position = UDim2.new(0, 8, 0, 8),
        Size = UDim2.new(1, -16, 1, -16),
        Parent = sourceWrap,
    })
    local previewWrap = rmake("Frame", {
        BackgroundColor3 = RT.EDITOR_BG,
        BorderSizePixel = 0,
        Position = UDim2.new(0.5, 5, 0, 10),
        Size = UDim2.new(0.5, -15, 1, -20),
        Parent = body,
    })
    rround(previewWrap, 5)
    routline(previewWrap, RT.BORDER, 0.5)
    local previewScroll = rmake("ScrollingFrame", {
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Position = UDim2.new(0, 8, 0, 8),
        Size = UDim2.new(1, -16, 1, -16),
        CanvasSize = UDim2.new(),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        ScrollingDirection = Enum.ScrollingDirection.Y,
        ScrollBarThickness = 3,
        ScrollBarImageColor3 = RT.BORDER,
        ScrollBarImageTransparency = 0.35,
        ClipsDescendants = true,
        Parent = previewWrap,
    })
    local previewLabel = rmake("TextLabel", {
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Text = "",
        RichText = true,
        Font = UI_FONT,
        TextSize = 15,
        TextColor3 = RT.TEXT,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Top,
        TextWrapped = true,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        Parent = previewScroll,
    })
    ----------------------------------------------------------------
    -- Insert tools: formatting, colours, fonts
    ----------------------------------------------------------------
    local formatRow = rmake("Frame", {
        BackgroundTransparency = 1,
        Position = UDim2.new(0, 10, 0, 92),
        Size = UDim2.new(1, -20, 0, 26),
        Parent = panel,
    })
    rmake("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal,
        VerticalAlignment = Enum.VerticalAlignment.Center,
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 4),
        Parent = formatRow,
    })
    local undoStack = {}
    local lastLoaded = ""
    -- Clicking a toolbar button takes focus off the TextBox, and an unfocused
    -- TextBox reports CursorPosition -1 and SelectionStart -1. The last good
    -- selection is cached so a button can still wrap what you highlighted.
    local selAnchor, selCaret = -1, 1
    local function refreshPreview()
        if not previewLabel or not sourceBox then
            return
        end
        local source = sourceBox.Text or ""
        if source == "" then
            previewLabel.Text = '<font color="#7A8598">The preview appears here.</font>'
            statusLabel.Text = "Empty - paste markup or pick a preset above."
            statusLabel.TextColor3 = RT.MUTED
            return
        end
        previewLabel.Text = source
        local depth, sizeDepth = 0, 0
        local problems, shown = {}, 0
        local function note(level, message)
            if shown < 6 then
                problems[#problems + 1] = { level = level, message = message }
                shown = shown + 1
            end
        end
        local pos, stop = 1, #source
        while pos <= stop do
            local openAt = string.find(source, "<", pos, true)
            if not openAt then
                break
            end
            local closeAt = string.find(source, ">", openAt + 1, true)
            if not closeAt then
                note("error", "a \"<\" is never closed")
                break
            end
            local inside = string.sub(source, openAt + 1, closeAt - 1)
            local closing = string.sub(inside, 1, 1) == "/"
            local body = closing and string.sub(inside, 2) or inside
            local name = string.match(body, "^%s*([%w]+)")
            if not name then
                note("error", "<" .. inside .. "> is not a tag")
            else
                name = string.lower(name)
                local known = false
                for _, tag in ipairs(RICH_TEXT.TAGS) do
                    if tag == name then
                        known = true
                        break
                    end
                end
                if not known then
                    note("error", "<" .. name .. "> is not a RichText tag")
                elseif name == "br" then
                    if closing then
                        note("warn", "<br> takes no closing tag")
                    end
                elseif closing then
                    if depth <= 0 then
                        note("error", "</" .. name .. "> closes nothing")
                    else
                        depth = depth - 1
                    end
                    if name == "font" and sizeDepth > 0 then
                        sizeDepth = sizeDepth - 1
                    end
                else
                    depth = depth + 1
                    if name == "font" then
                        local size = string.match(body, "size%s*=%s*[\"\']?([%d%.]+)")
                        if size then
                            sizeDepth = sizeDepth + 1
                            if sizeDepth > 1 then
                                note("warn", "nested font sizes: only the outermost counts")
                            end
                        end
                    end
                end
            end
            pos = closeAt + 1
        end
        if depth > 0 then
            note("error", depth .. " tag(s) never closed")
        end
        local plain = source
        for _ = 1, 6 do
            local reduced = string.gsub(plain, "<[^<>]*>", "")
            if reduced == plain then
                break
            end
            plain = reduced
        end
        plain = string.gsub(plain, "&lt;", "<")
        plain = string.gsub(plain, "&gt;", ">")
        plain = string.gsub(plain, "&amp;", "&")
        local characters = string.len(plain)
        local lines = 1
        for _ in string.gmatch(source, "\n") do
            lines = lines + 1
        end
        local summary = string.format("%d line(s) - %d character(s) - %d tag(s)", lines, characters, depth)
        local firstProblem = problems[1]
        if firstProblem then
            statusLabel.Text = summary .. " - " .. firstProblem.message
            statusLabel.TextColor3 = firstProblem.level == "error" and RT.ERROR_COLOR or RT.WARN_COLOR
        else
            statusLabel.Text = summary .. " - tags balanced"
            statusLabel.TextColor3 = RT.OK_COLOR
        end
    end
    local function setSource(text, record)
        if record and sourceBox and string.len(sourceBox.Text or "") > 0 then
            undoStack[#undoStack + 1] = sourceBox.Text
            if #undoStack > 25 then
                table.remove(undoStack, 1)
            end
        end
        if sourceBox then
            sourceBox.Text = text or ""
        end
        refreshPreview()
    end
    -- Wrap the selection (or leave a pair of empty tags at the caret).
    local function wrapSelection(openTag, closeTag, selfClosing)
        if not sourceBox then
            return
        end
        local text = sourceBox.Text or ""
        local length = string.len(text)
        -- Both properties are 1-based caret positions, not character indices, and
        -- SelectionStart is -1 when nothing is selected. Reading them as indices
        -- made the range spill outside the text, so the rebuilt string repeated
        -- the whole buffer before the tags.
        local caret = selCaret
        local anchor = selAnchor
        local live = sourceBox.CursorPosition
        if sourceBox:IsFocused() and type(live) == "number" and live >= 1 then
            caret = live
            anchor = sourceBox.SelectionStart or live
        end
        if anchor < 1 then
            anchor = caret
        end
        if anchor > length + 1 then
            anchor = length + 1
        end
        if caret < 1 or caret > length + 1 then
            caret = length + 1
        end
        local first = math.min(anchor, caret)
        local last = math.max(anchor, caret)
        -- The selection covers the characters between the two carets.
        local selected = string.sub(text, first, last - 1)
        if selfClosing then
            -- <br /> has no closing tag, so it replaces the selection (or lands
            -- at the caret) rather than wrapping anything.
            local at = first
            local rebuilt = string.sub(text, 1, at - 1)
                .. openTag
                .. string.sub(text, last)
            undoStack[#undoStack + 1] = text
            sourceBox.Text = rebuilt
            pcall(function()
                sourceBox.CursorPosition = at + string.len(openTag)
            end)
            refreshPreview()
            pcall(function() sourceBox:CaptureFocus() end)
            return
        end
        local rebuilt = string.sub(text, 1, first - 1)
            .. openTag
            .. selected
            .. closeTag
            .. string.sub(text, last)
        undoStack[#undoStack + 1] = text
        sourceBox.Text = rebuilt
        pcall(function()
            if selected == "" then
                -- Drop the caret between the tags so typing lands inside them.
                sourceBox.CursorPosition = first + string.len(openTag)
            else
                sourceBox.SelectionStart = first + string.len(openTag)
                sourceBox.CursorPosition = first + string.len(openTag) + string.len(selected)
            end
        end)
        refreshPreview()
        pcall(function() sourceBox:CaptureFocus() end)
    end
    local toolOrder = 0
    local function toolButton(label, callback, accent)
        toolOrder = toolOrder + 1
        local button = makeButton(formatRow, label, callback, accent)
        button.LayoutOrder = toolOrder
        button.Size = UDim2.fromOffset(math.max(48, 10 + string.len(label) * 7), 24)
        return button
    end
    toolButton("<b>", function() wrapSelection("<b>", "</b>") end)
    toolButton("<i>", function() wrapSelection("<i>", "</i>") end)
    toolButton("<u>", function() wrapSelection("<u>", "</u>") end)
    toolButton("<s>", function() wrapSelection("<s>", "</s>") end)
    toolButton("<br>", function() wrapSelection("<br />", "", true) end)
    toolButton("<stroke>", function() wrapSelection('<stroke color="#000000" thickness="2">', "</stroke>") end)
    toolButton("<font>", function() wrapSelection('<font color="#FFFFFF" size="16">', "</font>") end)
    toolButton("<smallcaps>", function() wrapSelection("<smallcaps>", "</smallcaps>") end)
    local colorRow = rmake("Frame", {
        BackgroundTransparency = 1,
        Position = UDim2.new(0, 10, 0, 124),
        Size = UDim2.new(1, -20, 0, 24),
        Parent = panel,
    })
    rmake("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal,
        VerticalAlignment = Enum.VerticalAlignment.Center,
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 4),
        Parent = colorRow,
    })
    local colorOrder = 0
    for _, swatch in ipairs(RICH_TEXT.COLORS) do
        colorOrder = colorOrder + 1
        local chip = rmake("TextButton", {
            Text = swatch.label,
            AutoButtonColor = false,
            BackgroundColor3 = Color3.fromHex(swatch.hex),
            BorderSizePixel = 0,
            Font = UI_FONT,
            TextSize = 10,
            TextColor3 = Color3.fromRGB(12, 12, 16),
            LayoutOrder = colorOrder,
            Size = UDim2.fromOffset(64, 22),
            Parent = colorRow,
        })
        rround(chip, 4)
        chip.Activated:Connect(function()
            wrapSelection('<font color="' .. swatch.hex .. '">', "</font>")
        end)
    end
    local fontRow = rmake("ScrollingFrame", {
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Position = UDim2.new(0, 10, 0, 156),
        Size = UDim2.new(1, -20, 0, 26),
        CanvasSize = UDim2.new(),
        AutomaticCanvasSize = Enum.AutomaticSize.X,
        ScrollingDirection = Enum.ScrollingDirection.X,
        ScrollBarThickness = 0,
        ClipsDescendants = true,
        Parent = panel,
    })
    rmake("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal,
        VerticalAlignment = Enum.VerticalAlignment.Center,
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 4),
        Parent = fontRow,
    })
    local fontOrder = 100
    for _, family in ipairs(RICH_TEXT.FONTS) do
        fontOrder = fontOrder + 1
        local chip = makeButton(fontRow, family, function()
            wrapSelection('<font family="' .. family .. '">', "</font>")
        end)
        chip.LayoutOrder = fontOrder
        chip.Size = UDim2.fromOffset(math.max(74, 10 + string.len(family) * 7), 22)
    end
    ----------------------------------------------------------------
    -- Wiring
    ----------------------------------------------------------------
    local function rememberSelection()
        if not sourceBox then
            return
        end
        local caret = sourceBox.CursorPosition
        local anchor = sourceBox.SelectionStart
        if type(caret) == "number" and caret >= 1 then
            selCaret = caret
            selAnchor = (type(anchor) == "number" and anchor >= 1) and anchor or caret
        end
    end
    sourceBox:GetPropertyChangedSignal("CursorPosition"):Connect(rememberSelection)
    sourceBox:GetPropertyChangedSignal("SelectionStart"):Connect(rememberSelection)
    sourceBox:GetPropertyChangedSignal("Text"):Connect(function()
        local length = string.len(sourceBox.Text or "")
        if selCaret > length + 1 then
            selCaret = length + 1
        end
        if selAnchor > length + 1 then
            selAnchor = length + 1
        end
        refreshPreview()
    end)
    copyButton = makeButton(header, "Copy", function()
        local text = sourceBox.Text or ""
        if type(setclipboard) ~= "function" then
            statusLabel.Text = "This executor has no setclipboard."
            statusLabel.TextColor3 = RT.ERROR_COLOR
            return
        end
        if pcall(setclipboard, text) then
            statusLabel.Text = string.format("Copied %d characters to the clipboard.", string.len(text))
            statusLabel.TextColor3 = RT.OK_COLOR
        else
            statusLabel.Text = "Could not copy the markup."
            statusLabel.TextColor3 = RT.ERROR_COLOR
        end
    end)
    pasteButton = makeButton(header, "Paste", function()
        if type(getclipboard) ~= "function" then
            statusLabel.Text = "This executor has no getclipboard; use Ctrl+V in the box."
            statusLabel.TextColor3 = RT.WARN_COLOR
            return
        end
        local ok, text = pcall(getclipboard)
        if not ok or type(text) ~= "string" then
            statusLabel.Text = "Could not read the clipboard."
            statusLabel.TextColor3 = RT.ERROR_COLOR
            return
        end
        setSource(text, true)
    end)
    clearButton = makeButton(header, "Clear", function()
        if string.len(sourceBox.Text or "") > 0 then
            undoStack[#undoStack + 1] = sourceBox.Text
        end
        sourceBox.Text = ""
        refreshPreview()
    end)
    saveButton = makeButton(header, "Save", function()
        local text = sourceBox.Text or ""
        if text == "" then
            statusLabel.Text = "Nothing to save yet."
            statusLabel.TextColor3 = RT.WARN_COLOR
            return
        end
        if type(writefile) ~= "function" or type(listfiles) ~= "function" then
            statusLabel.Text = "This executor has no file API."
            statusLabel.TextColor3 = RT.ERROR_COLOR
            return
        end
        local folder = "MAS_Code"
        if type(makefolder) == "function" then
            pcall(makefolder, folder)
        end
        local stamp = DateTime.now():FormatLocalTime("YYmmdd_HHmmss", "en-us")
        local target = folder .. "/richtext_" .. stamp .. ".txt"
        local ok = pcall(writefile, target, text)
        if ok then
            statusLabel.Text = "Saved " .. target
            statusLabel.TextColor3 = RT.OK_COLOR
        else
            statusLabel.Text = "Could not write " .. target
            statusLabel.TextColor3 = RT.ERROR_COLOR
        end
    end)
    copyButton.Size = UDim2.fromOffset(56, 24)
    pasteButton.Size = UDim2.fromOffset(56, 24)
    clearButton.Size = UDim2.fromOffset(56, 24)
    saveButton.Size = UDim2.fromOffset(56, 24)
    copyButton.Position = UDim2.new(1, -4 * 60, 0, 12)
    pasteButton.Position = UDim2.new(1, -3 * 60, 0, 12)
    clearButton.Position = UDim2.new(1, -2 * 60, 0, 12)
    saveButton.Position = UDim2.new(1, -60, 0, 12)
    local presetOrder = 0
    for _, preset in ipairs(RICH_TEXT.PRESETS) do
        presetOrder = presetOrder + 1
        local chip = makeButton(presetList, preset.name, function()
            setSource(preset.text, true)
        end)
        chip.LayoutOrder = presetOrder
        chip.Size = UDim2.fromOffset(84, 24)
    end
    if type(setclipboard) ~= "function" then
        copyButton.TextColor3 = RT.MUTED
    end
    -- First paint: open on a template so the tab is not an empty puzzle.
    sourceBox.Text = RICH_TEXT.PRESETS[1].text
    refreshPreview()
    RichTextTab.setSource = setSource
    end
end)
if not rtOk then warn("Rich Text tab failed to build: " .. tostring(rtErr)) end
-- ==========================================================================
-- Update log: version history, mirrored at the top of this file.
-- ========================================================================== 
local updateStatusLabel
local checkingForUpdates = false
function NS.checkForUpdates()
    if unloaded or checkingForUpdates then
        return
    end
    checkingForUpdates = true
    if updateStatusLabel then
        updateStatusLabel:Set("Checking the published version...")
    end
    if not NS.httpGetFunction() then
        checkingForUpdates = false
        if updateStatusLabel then
            updateStatusLabel:Set("Update check unavailable: this executor does not expose game:HttpGet.")
        end
        return
    end
    task.spawn(function()
        local body, fetchError = NS.httpGetText(VERSION_URL)
        checkingForUpdates = false
        if unloaded then
            return
        end
        if type(body) ~= "string" then
            if updateStatusLabel then
                updateStatusLabel:Set("Update check failed: " .. tostring(fetchError))
            end
            return
        end
        local latest = NS.parseVersionNumber(body)
        local current = NS.parseVersionNumber(SCRIPT_VERSION) or 0
        if not latest then
            if updateStatusLabel then
                updateStatusLabel:Set("Update check failed: the version feed returned no number.")
            end
            return
        end
        if latest > current then
            if updateStatusLabel then
                updateStatusLabel:Set(string.format("Update available: v%d is published; this build is v%s. Re-execute the newest release.", latest, SCRIPT_VERSION))
            end
            updateBadge = string.format("v%d available", latest)
            NS.refreshWindowTitle()
        elseif latest < current then
            if updateStatusLabel then
                updateStatusLabel:Set(string.format("This build is newer than the published version (running v%s; feed says v%d).", SCRIPT_VERSION, latest))
            end
        else
            if updateStatusLabel then
                updateStatusLabel:Set(string.format("Up to date: published v%d, running v%s.", latest, SCRIPT_VERSION))
            end
        end
    end)
end
	-- Split the log so the version list stays readable: the notes for the current
	-- version on top, the changelog page, and the update-check controls on their own.
	local updateLogTabs = UpdateTab:CreateSubTabs({
	    { Name = "v" .. SCRIPT_VERSION },
	    { Name = "Changelog" },
	    { Name = "Update check" },
	})
	updateLogTabs:Select("v" .. SCRIPT_VERSION)
    UpdateTab:CreateLabel("MAS Code Interpreter - current version v" .. SCRIPT_VERSION)
    UpdateTab:CreateLabel("v8 - end of v8")
    UpdateTab:CreateLabel("- Logic graph now converts to Luau: a Luau button in the graph header turns every block and signal id into one script and shows it in a window. View in editor opens it in the Editor tab as an unsaved buffer without writing a file, Save writes MAS_Code/LogicGraph.luau, and Copy copies the source. Every block becomes a handler on its ClassId ids and calls emit for its output signals; events, touches, prompts, delays, sequences, rate limits, randomizers, gates, GUI buttons and commands keep their payloads.")
    UpdateTab:CreateLabel("- ExecuteCommand(command) is a new editor API, installed like LocalRequire into the executor globals and removed on unload. Any script run from the Editor tab (Run or Exec) can call it to send a command through HD Admin's RequestCommand; a missing ; prefix is added. It returns true and the sent command, or false and the reason. The README Editor tab section documents it.")
    UpdateTab:CreateLabel("- New event hooks for Editor scripts, plain globals like the data collectors: onJoin(fn), onLeave(fn), onSpawn(fn), onDeath(fn), onChat(fn), onTouch(classId, fn) and onPrompt(classId, fn), each with a ...Json twin. The callback gets one table with event, plr, displayName, userId and the event fields; the Json twin gets the same data as a JSON string like {\"event\":\"chat\",\"plr\":\"p0rtant\",\"msg\":\"hello\"}. Each call returns a stop function, and unload disconnects every listener.")
    UpdateTab:CreateLabel("- New Players tab: every player in the server with HD Admin rank, account age, live distance and health; search by name, @username or user id; Teleport moves you next to the player and Copy info copies name, @username and user id. The list updates by itself and ranks re-read every 15 seconds.")
    UpdateTab:CreateLabel("- New Settings -> Auto-reload after teleport toggle: queues this script with queue_on_teleport to re-read the script file from the executor workspace and run it on the next server, so the window comes back after a hop without a manual re-execute.")
    UpdateTab:CreateLabel("- Fixed errors found in the final v8 check: Model tab Export logic graph and Import logic graph now reach the graph snapshot and import panel, saved loader URLs load back from settings, Merge models now applies, console Copy and graph JSON import read their locals after declaration, the build focus hold handler uses a valid Players read, the Stats focus button no longer calls an undefined getBuildInfo, and the Auto Prompt preset no longer carries a broken build info overlay that stopped it before its window built.")
    UpdateTab:CreateLabel("- Fixed the Crashing tab rejecting normal btools: the check now ignores spaces and case (Building Tools, BuildingTools, Building Tools by F3X and B-Tools all match), accepts classic HopperBin tools, and looks one level deeper inside the character and backpack.")
    UpdateTab:CreateLabel("- New Find and Replace in the Editor tab: the sidebar Find button, or Ctrl+F while the code pane is focused, opens a find bar over the code. It searches the active file case-insensitively, selects each match and scrolls it into view, and steps with Prev / Next. Replace replaces the current match or the next one; Replace All replaces every match at once. Escape closes the bar.")
    UpdateTab:CreateLabel("- Editor readability: code text is 15 px instead of 14 px, the gutter line numbers and comment colour are brighter, and a faint band marks the current line while the code pane has focus. The caret, selection bands and mouse mapping use the same measured metrics as the glyphs.")
    UpdateTab:CreateLabel("- End of v8. This is the final v8 build.")
    UpdateTab:CreateLabel("v7")
    UpdateTab:CreateLabel("- New Server tab: read-only inspection of the HD Admin server this game is running. Refresh server info prints the server name, category, access and description from SSGeneral. Read rank ladder pulls Ranks, PermRanks and Permissions from RetrieveRanksInfo instead of trusting a wiki table, and it is the only authority: the live ladder is 0 Player, 1 VIP, 3 Mod, 5 Admin, 7 Head Admin, 10 Server Owner, 11 Overseers, 12 Developer, so the numbers some pages publish are wrong. The Who is ranked here button lists every player the server ranks, and it says whether your local player is ranked from RetrieveServerRanks so it can match your own entry when the server ranks you.")
    UpdateTab:CreateLabel("- Logic graph editing mode: the graph header has an Edit mode button, available only with btools or Admin rank or higher. In edit mode each node has an ✎ edit button (command text, input signal ids for wiring, and the block payload as JSON) and a W button that wires one node's first output signal into another node; Clear inputs removes every input wire. Edits are written to the block's Inserted payload and ClassId attribute on your client, then the graph refreshes.")
    UpdateTab:CreateLabel("- The Crashing tab has a Parts per second box (default 200) and a Target part amount slider (default 100000). The button is enabled only when you hold btools (Building Tools) or your HD Admin rank is Admin or higher. Pressing it selects all parts and duplicates them (each new part is a copy of an existing part), repeating until the target part amount is reached; new parts are parented to the folder the source parts are in, and the status shows created / target. Only parts are duplicated; the logic blocks' physical I/O nodes and wires are left alone. Every part is then sized to 2048x2048x2048.")
    UpdateTab:CreateLabel("- The Server tab has a Command box. Type a command and press Enter, or press Send command. It sends through HD Admin's RequestCommand; a command without the needed rank returns quietly and does nothing, so the label says it was sent and does not claim success. Text without a prefix gets \";\" added automatically. That refusal was measured on a live server: ;speed me 100 left WalkSpeed at 16 and ;god me left MaxHealth at 100 while the server pushed an Error event back.")
    UpdateTab:CreateLabel("- Every remote shape in the Server tab was verified against a running server before being written: SSGeneral, SSLighting, SSTools, SSGlobalSaves, SSMapSaves, RetrieveRanksInfo and RetrieveServerRanks all answer without rank, while SSStats and SSTeams are gated and return nil. HDAdminMain is unreachable from an injected script because _G.HDAdminMain is nil and getgenv is a different table, so everything goes through Signals:FindFirstChild instead.")
    UpdateTab:CreateLabel("- New Server icon is drawn, not a glyph: three stacked rack slots with a status dot, so it cannot fall back to a missing character the way a BuilderIcons name might.")
    UpdateTab:CreateLabel("v6")
UpdateTab:CreateLabel("- Sub-tabs exist: Tab:CreateSubTabs({...}) puts a tab strip inside any page and re-points the row factory at the visible one, so widgets built after the call land on the right page. The Update Log uses it: v6 notes, the full changelog and the update check are now three pages instead of one long scroll.")
	updateLogTabs:Select("Changelog")
    if not IS_MAS then
        UpdateTab:CreateLabel("Note: Stats, Model, Validate and Settings are Make a Server! features; Export, Scripts and Editor work everywhere.")
    end
    UpdateTab:CreateLabel("- Theme switching rebuilt: hand-built panels repaint themselves through a shared style-repaint list, missing palette slots fall back to the defaults capture, and Ocean, Orange and Violet gained the AccentText they were missing. The saved style now re-applies after the window builds instead of carving a broken one into it.")
    UpdateTab:CreateLabel("- Custom UI style: Settings -> UI style has a Custom (RGB) entry with three red, green and blue sliders and a live swatch. The accent you pick becomes the whole palette - the greys are generated from its hue at low saturation, so a crimson accent gives warm charcoal instead of the same flat grey - and the choice is saved with the settings.")
    UpdateTab:CreateLabel("- Style switching actually repaints now: every element remembers which palette slot it was painted from, so picking a style rewrites the window, the strokes, the drawn tab icons and the Rich Text panel instead of only the accent.")
    UpdateTab:CreateLabel("- Fixed the theme switch crash on EditorTheme.repaint: the editor palette table is declared far below the style applier, so the applier was reading a nil global. It now uses a forward declaration and skips the repaint when the editor has not been built yet.")
    UpdateTab:CreateLabel("- Rich Text buttons now wrap what you highlighted: select a word, press <b>, and it becomes <b>word</b>. The editor remembers the selection because clicking a button blurs the TextBox, which otherwise reports an empty caret and wrapped the wrong text.")
    UpdateTab:CreateLabel("- The <br> quick button now inserts one line break where you are: it replaces a selection instead of wrapping a pair around nothing, and leaves the caret after the break so you can keep typing.")
    UpdateTab:CreateLabel("- Fixed \"attempt to index nil with 'Instance'\" when switching UI style: the style applier was written before the window existed, so it read an undeclared global. It now uses a forward-declared main window handle, and the window close handler no longer binds to the Auto Prompt window.")
    UpdateTab:CreateLabel("- Rich Text quick buttons no longer duplicate the buffer: they read the caret position and selection as 1-based caret marks, so the tags wrap the selection (or drop an empty pair at the caret) instead of copying the whole text.")
    UpdateTab:CreateLabel("- Rich Text tab layout rebuilt: the preset bar, format buttons, colour swatches and font row each get their own line above the editor instead of stacking on top of the source and preview boxes.")
    UpdateTab:CreateLabel("- Fixed a crash when the build-focus helper started: it reached for a RunService global that was never declared, so the heartbeat that steps the camera tween now fetches the service directly (same for the constellation Heartbeat).")
    UpdateTab:CreateLabel("- The Rich Text panel and its HUD constants now build inside their own function instead of directly in the main chunk, so their locals no longer share the 200-register budget with the rest of the script.")
    UpdateTab:CreateLabel("- Fixed the register overflow: the Rich Text palette constants and the HUD colours now live in tables, so the main chunk no longer runs out of local registers when the compiler allocates the editor's colours.")
    UpdateTab:CreateLabel("- New Rich Text tab: type or paste Roblox RichText markup in the left box and it renders live beside it, with the fonts, colours, stroke and line breaks a real TextLabel shows. Formatting buttons (bold, italic, underline, strike, break, stroke, font, small caps), colour swatches and font chips wrap the selection or drop an empty pair at the caret, so nothing has to be retyped. A tag walker names unbalanced or unknown tags in the header instead of letting the preview quietly disagree with the result, and Copy, Paste, Clear and Save (to a .txt in MAS_Code) sit next to five templates.")
    UpdateTab:CreateLabel("- Build info overlay: the two parts the game resizes when your build hits its part limit (build.Info.firstPart while shrinking, lastPart while growing) are now labelled on screen with corner brackets that tint with distance, so you can see which part is holding the count up. It runs off one 20 Hz heartbeat and does nothing while it is off. Settings -> Build info overlay turns it on or off and sets the near distance; the Stats tab has a button that focuses the part that limited the build (the camera sweeps onto it and hands control straight back).")
    UpdateTab:CreateLabel("- Model tab: Show model folder prints the folder the import list scans, the executor workspace, whether isfolder accepts it and the first entries listfiles returns - which is what tells you why the picker says No model files found.")
    UpdateTab:CreateLabel("- Scripts tab remembers loader URLs: Save current URL keeps up to 20 https:// loaders newest first in the settings file, the Saved URLs dropdown refills the URL box, Remove current URL deletes one, and Load saved URL runs it. Entries survive a re-execute and anything in the file that is not an https:// string is ignored.")
    UpdateTab:CreateLabel("- UI styles: Settings -> UI style repaints the whole window - nine palettes (Default, Ocean, Orange, Red, Peach, Mint, Violet, Gold, Mono) that change the accent and the greys around it across every tab, toggle, text box, drawn tab icon, build marker and the editor surface, with hover shades derived from the accent so a red window never flashes blue. The choice is saved with the settings and applied before the first frame after a re-execute.")
    UpdateTab:CreateLabel("- Tab icons: Validate, Settings, Editor and Users now have icons of their own (check, sliders, pen and person), so every row in the sidebar has one; they tint with the selected tab like the drawn Stats, Model and Update Log icons.")
    UpdateTab:CreateLabel("- Model import is much faster: names are grouped (one SetName call per distinct name instead of one per part), the four property syncs travel as chunks with all four calls in flight at once, and meshes, textures, decorations, ClassId configuration and the group are sent as list chunks instead of one round trip each. A plain build needs about half the server calls it did before and textured or logic-heavy builds save far more; the visual refresh now happens once at the end instead of several times mid-import.")
    UpdateTab:CreateLabel("- New Scripts preset: Auto Prompt (VLib) - an autofarm window that fires ProximityPrompts near your character, with auto-fire, instant hold, a once-only hold button and delay/range sliders. It is the CalmLib original ported to VLib, runs inline with no loader URL, and toggling off stops its loop at once.")
    UpdateTab:CreateLabel("- New live console under the editor: print, warn and errors from anything Exec or Run starts appear as they happen, coloured by kind, with Copy and Clear in its header and the tail followed automatically unless you scroll up to read history. It also fills the empty band that used to sit under the editor: the panel had a fixed 520 px height, so the rows below the editor were never painted by anything, and it now sizes itself to its contents.")
    UpdateTab:CreateLabel("- Saving and loading keeps every mesh: a SpecialMesh child in a .rbxm (such as an R6 Head or Torso mesh) lost its MeshType and came back as an empty FileMesh, and a scaled SpecialMesh on a MeshPart came back unscaled. Every entry now records its MeshType, so Head, Torso, Wedge, Sphere, Cylinder and Brick meshes return as themselves in the JSON, .rbxm and chunked import paths. An older JSON file with no MeshType and an empty MeshId gets Head or Torso from the part name and Brick otherwise, instead of an invisible FileMesh, and capitalised keys such as MeshId or MeshType are read too.")
    UpdateTab:CreateLabel("- Logic graph additions: a Vacant IDs button opens a sub-window that lists every unused whole-number ClassId from 1 to 9999 as intervals (for example 1-9100, 9102-9999); decimals and ids outside 1-9999 are ignored. Every node now has an F button in its top-right corner next to i and TP; clicking it opens a separate Fire node window for that node. The window fires the node's own ClassId (the first whole id from 1 to 9999 on the block); nodes with no ClassId fall back to the lowest vacant temp id. Its firing player dropdown lists the players in the server, and the field still accepts a typed name. Press Fire ;signalas to send the HD Admin command ;signalas <player> <id> through RequestCommand; the window reports Sent or the error it got back, and closing it releases the temp id. It reports Sent or the error it got back, and closing the node releases the temp id again.")
    UpdateTab:CreateLabel("- Helpers are now methods on one namespace table (the NS table) instead of one chunk local each: the main chunk declares 109 locals where it used to declare 207, well under Roblox's 200-local register cap that stopped the script before its window could be built.")
    UpdateTab:CreateLabel("v5")
    UpdateTab:CreateLabel("- New Users tab: a live list of copies of this script that are running right now (heartbeat through the public ntfy.sh relay), refreshed by itself every 30 seconds; there is no refresh button to press. Only display name, user id, place, server id and join code are shared; Settings -> Live presence turns it off completely. The server join code (the four characters the lobby panel shows, like 4C3P) is read off that panel automatically and there is no box to type one in, so a copy cannot make itself look like it is in your server: copies showing the same code really are in the same server, a saved code is only trusted in the server it was read in and is dropped on join, and a flood of invented ids is capped so it cannot bury the real people. The join code is only read inside Make a Server!: in any other game the tab is a plain list and no code is read, sent or shown.")
    UpdateTab:CreateLabel("- The editor colours Luau as you type with a single render pass: the text box keeps focus, input and selection state, its own glyphs are hidden, and one RichText layer draws every character, so there is no double image. Selection bands and the blinking caret are drawn to match that layer exactly, and long files up to the editor cap stay coloured in stacked line chunks.")
    UpdateTab:CreateLabel("- Selecting text with the mouse now works below the first ~400 lines too: the TextBox only hit-tests its first 16,384 glyphs, so clicks past that snapped back near the top. The pointer is mapped to the text offset directly, including drag selection, shift-click, double-click word select and auto-scroll while dragging outside the pane. Mouse-down also converts its position with the GUI inset, so the selection no longer sits a few lines above the click.")
    UpdateTab:CreateLabel("- Editor work on long files is lighter: the colour pass and chunk splitter are single-pass, caret/selection/status use a cached line index, completion is not rebuilt when the word did not change, and layout only updates when the line count or height changes.")
    UpdateTab:CreateLabel("- Exec runs the selected text, or the whole file when nothing is selected, and shows the value a single-line expression returns; Run compiles and runs the whole file. The editor remembers the caret and selection across the focus loss a button click causes, so Exec still runs what you picked.")
    UpdateTab:CreateLabel("- LocalRequire(path) loads a .luau/.lua file from MAS_Code as a module: \"./util\" resolves next to the file that is running, \"lib/util\" and \"lib.util\" resolve from the MAS_Code root, results are cached per file, circular requires error, and Roblox's own require is untouched, so require(ModuleScript) still behaves like any executor chunk.")
    UpdateTab:CreateLabel("- The window is resizable: drag any edge or corner (480x300 minimum, clamped to the viewport). Minimize restores the dragged size and the editor relays out live.")
    UpdateTab:CreateLabel("- Removed the window/tab CanvasGroups so text renders at native resolution; editor code is 14px with a 14px line height, matching what Font.Code actually lays out.")
    UpdateTab:CreateLabel("- Editor paths resolve . and .. segments, joined paths are normalized, and recursive delete stays inside the folder it started from; delfile/delfolder results are verified.")
    UpdateTab:CreateLabel("v4")
    UpdateTab:CreateLabel("- New Editor tab: multi-file Luau editor with file tabs, a MAS_Code file browser, folder navigation, new file/folder, rename, delete, save/save-as, line numbers, modified indicators, Luau syntax check and Run. Files use the executor file API and are saved where you point them.")
    UpdateTab:CreateLabel("- Version check: the Update Log asks https://pastebin.com/raw/Kj7ktJZE for the published number, compares it with v" .. SCRIPT_VERSION .. ", reports up to date/update available, and marks the window title when a newer build exists.")
    UpdateTab:CreateLabel("- New Scripts tab: Infinite Yield, Dark Dex, Dex++, Cobalt Spy, Hydroxide, SimpleSpy and custom HTTPS loaders; IY, Dark Dex and Dex++ use loadstring(game:HttpGet(...)), capability checks run first, and Copy loader code is included.")
    UpdateTab:CreateLabel("- Model tab scans MAS_Models and its subfolders, has a text filter and a single-select Pick import file dropdown, and imports .rbxm without changing the extension. Rename/duplicate keep subfolders; Copy selected path is new.")
    UpdateTab:CreateLabel("- Import now refuses to run without server-sided Building Tools and equips one copy automatically when it is in the backpack.")
    UpdateTab:CreateLabel("- Models: export/import .json or binary .rbxm; exports omit Inserted script payloads, and the Backup name field works in export-only places too.")
    UpdateTab:CreateLabel("- Import places anchored parts first, then unanchored ones, so a build does not collapse while it loads.")
    UpdateTab:CreateLabel("- Merge mode skips parts already sitting in the same spot; autosave writes a snapshot every 5 minutes and keeps the newest 8.")
    UpdateTab:CreateLabel("- New Validate tab: unconnected inputs and duplicated output signals, plus Focus next issue to fly the camera to each one.")
    UpdateTab:CreateLabel("- Stats show a per-opcode breakdown; the Main tab has a Freeze visuals toggle for heavy servers.")
    UpdateTab:CreateLabel("- Input and output ports sit in a tight two-row cluster in the centre of each block and wires attach to the ports instead of one shared point.")
    UpdateTab:CreateLabel("- Refresh work is cached and port-indexed, so large builds redraw with less scanning per block; stats name each opcode.")
    UpdateTab:CreateLabel("- Settings tab: persistent label appearance, four label styles (Detailed, Compact, Badge, Minimal), wire animation/thickness and Low/Balanced/High performance presets.")
    UpdateTab:CreateLabel("- Logic graph settings: hide connection wires, pause the backdrop, set background transparency, remember window size/pan/zoom, and reset the layout.")
    UpdateTab:CreateLabel("- Fixed settings loading so toggles turned off stay off after re-execution; this also covers the new graph toggles.")
    UpdateTab:CreateLabel("- VLib is embedded (trimmed to the controls this script uses), so startup no longer fetches it from GitHub; icon fonts are cached, button actions run immediately, default toggles no longer rebuild during startup, and long textbox labels wrap.")
    UpdateTab:CreateLabel("v3")
    UpdateTab:CreateLabel("- Outside Make a Server! the window only has an Export tab; nothing is scanned and no visuals are built.")
    UpdateTab:CreateLabel("- Logic Graph has a Refresh button that rebuilds nodes from the live workspace and keeps the window rect and pan/zoom.")
    UpdateTab:CreateLabel("v2")
    UpdateTab:CreateLabel("- Model tab: export the whole build to a local JSON file and rebuild it through the game's own build remotes (offset + progress).")
    UpdateTab:CreateLabel("- Export skips Terrain, player characters and the interpreter's own wire parts.")
    UpdateTab:CreateLabel("- Labels and wires refresh in place, so moving a part no longer freezes the client.")
    UpdateTab:CreateLabel("- Logic gate operators fixed: 0 ==, 1 <=, 2 >=, 3 <, 4 >.")
    UpdateTab:CreateLabel("- Logic gate nodes in the Logic Graph now read as a black box: comparison on line one, then indented true-> and false-> branches.")
    UpdateTab:CreateLabel("- Block payloads and ClassId values are decoded once and cached; unchanged blocks skip the label parser, and imports refresh once at the end.")
    UpdateTab:CreateLabel("v1")
    UpdateTab:CreateLabel("- Workspace scan, logic block billboards, wire connectors, stats.")
    UpdateTab:CreateLabel("- Logic Graph with per-kind code boxes.")
	updateLogTabs:Select("Update check")
    updateStatusLabel = UpdateTab:CreateLabel("Update check: waiting for the background check...")
    UpdateTab:CreateButton({Name = "Check for updates", Callback = NS.checkForUpdates})
    UpdateTab:CreateLabel("Version source: " .. VERSION_URL)
	updateLogTabs:Select("v" .. SCRIPT_VERSION)
-- Saved UI style. Deferred until here on purpose: the window is fully built, so
-- the repaint has every tab, the editor and the hand-built panels to touch.
-- Direct call, no picker indirection: a nil picker used to make a saved style
-- silently not apply on load.
task.defer(function()
    pcall(NS.applyUiStyle, settings.uiStyle or "Default")
    pcall(NS.applyAutoReload)
end)
-- Do not block window construction on the network. The button reruns the check.
task.spawn(NS.checkForUpdates)
masInterpreter.version = SCRIPT_VERSION
unloadInterpreter = function()
    if unloaded then
        return
    end
    unloaded = true
    -- The editor installs LocalRequire into the executor globals; take it back
    -- out (or restore whatever was there before) as part of teardown.
    if editorModuleRestore then
        pcall(editorModuleRestore)
        editorModuleRestore = nil
    end
    -- Stop the heartbeat loop first: nothing should publish while the tree is
    -- being torn down.
    pcall(presence.stop)
    for _, connection in ipairs(trackedConnections) do
        connection:Disconnect()
    end
    table.clear(trackedConnections)
    -- Destroy every label and wire attachment, not just the first one on a
    -- part, and also catch billboards that ended up outside the scanned parts.
    local function isOurs(name)
        return name == "LogicBlockGui"
            or name:match("^MAS_WireAttachment")
            or name:match("^WireConnector_")
            or name:match("^MovingArrow_")
    end
    for _, part in ipairs(NS.findAllBasePartsRecursive()) do
        for _, child in ipairs(part:GetChildren()) do
            if isOurs(child.Name) then
                child:Destroy()
            end
        end
    end
    -- The neon port balls and connector cubes live on the parts themselves, so
    -- sweep the world too in case a part moved or was reparented mid-session.
    for _, descendant in ipairs(workspace:GetDescendants()) do
        if isOurs(descendant.Name) then
            descendant:Destroy()
        end
    end
    local wires = workspace:FindFirstChild("MAS_VisualWires")
    if wires then
        wires:Destroy()
    end
    -- A fly-over in progress must not outlive the interpreter.
    if type(focusCleanup) == "function" then
        pcall(focusCleanup)
    end
    local camera = workspace.CurrentCamera
    if camera and camera.CameraType == Enum.CameraType.Scriptable then
        camera.CameraType = Enum.CameraType.Custom
    end
    -- Duplicate graph screens pile up across re-executions, so destroy every
    -- copy in PlayerGui and in the executor container instead of just one.
    local containers = {
        game:GetService("Players").LocalPlayer:FindFirstChildOfClass("PlayerGui"),
        type(gethui) == "function" and gethui() or nil,
        game:GetService("CoreGui"),
    }
    for _, container in ipairs(containers) do
        if container then
            for _, child in ipairs(container:GetChildren()) do
                if child.Name == "MAS_LogicGraph" then
                    child:Destroy()
                end
            end
        end
    end
    for _, container in ipairs(containers) do
        if container then
            for _, gui in ipairs(container:GetDescendants()) do
                if gui:IsA("ScreenGui") then
                    local ours = false
                    for _, descendant in ipairs(gui:GetDescendants()) do
                        if descendant:IsA("TextLabel")
                            and descendant.Text:match("^MAS Code Interpreter v") then
                            ours = true
                            break
                        end
                    end
                    if ours then
                        gui:Destroy()
                    end
                end
            end
        end
    end
    -- Leaving these behind meant the old window could still be driven through
    -- masInterpreter.toggle after unload, which rebuilt billboards on top of a
    -- window that no longer existed.
    -- The console hook is global: restore print/warn/error here or the next
    -- execute wraps the wrapper and prints every line twice.
    if type(NS.removeConsoleHook) == "function" then
        pcall(NS.removeConsoleHook)
    end
    -- The fire node is a UI-only node: no block, no ports, no wires. Closing its
    -- section drops the temp id, and teardown drops the whole screen with it.
    masInterpreter = nil
    if type(getgenv) == "function" then
        getgenv().MAS_CodeInterpreter_Unload = nil
    end
end
-- The title-bar × runs the same teardown as Destroy GUI, so closing the window
-- never leaves billboards, wires, graph copies or connections behind. The
-- handler returns true to tell the window it was handled.
MainWindow.OnClose(function()
    if not unloadInterpreter then
        return false
    end
    local frame = MainWindow.Instance
    if frame and frame.Parent then
        pcall(function()
            frame:TweenSize(
                UDim2.fromOffset(frame.AbsoluteSize.X, 0),
                Enum.EasingDirection.In,
                Enum.EasingStyle.Quad,
                0.18,
                true
            )
        end)
        task.wait(0.18)
    end
    unloadInterpreter()
    return true
end)
-- A same-server player leaving updates the list now; the local player leaving
-- says goodbye to the relay so other servers drop the row on their next poll.
local presencePlayers = game:GetService("Players")
track(presencePlayers.PlayerRemoving:Connect(function(player)
    if player == presencePlayer then
        pcall(NS.presenceLeave)
    elseif player then
        local entry = presence.entries[player.UserId]
        if entry and entry.job == (game.JobId or "") and entry.place == game.PlaceId then
            presence.entries[player.UserId] = nil
        end
        NS.presenceNotify()
    end
end))
track(presencePlayer.AncestryChanged:Connect(function(_, parent)
    if parent == nil then
        pcall(NS.presenceLeave)
    end
end))
-- The live counter starts last, once the window and the Users tab exist, so the
-- very first poll can paint straight into them.
presence.start()
-- By the time a style is applied the editor has already built itself, so this
-- takes its first look at the shipped colours and every later call returns at
-- once. It stays on the top-level local path because nothing defers it.
NS.captureEditorBase()
-- The saved style was applied by the task.defer near the end of the Update Log
-- section, on the next frame: the chunk has finished allocating its registers by
-- then, and every tab has built its instances from the palette. Calling it here
-- as well would inspect every descendant twice in the same frame.
if type(getgenv) == "function" then
    getgenv().MAS_CodeInterpreter_Unload = unloadInterpreter
end



local function getSyncEndpoint(timeout)
	local deadline = os.clock() + (timeout or 10)
	while os.clock() < deadline do
		local player = game:GetService("Players").LocalPlayer
		local character = player and player.Character
		local tool = character and character:FindFirstChild("Building Tools")
		if not tool then
			local backpack = player and player:FindFirstChildOfClass("Backpack")
			tool = backpack and backpack:FindFirstChild("Building Tools")
		end
		local syncAPI = tool and tool:FindFirstChild("SyncAPI")
		local endpoint = syncAPI and syncAPI:FindFirstChild("ServerEndpoint")
		if endpoint and endpoint:IsA("RemoteFunction") then
			return endpoint
		end
		task.wait(0.1)
	end
	return nil
end

local function syncConfigure(entries)
	local endpoint = getSyncEndpoint(10)
	if not endpoint then
		return false, "Building Tools.SyncAPI.ServerEndpoint not found"
	end
	local ok, err = pcall(function()
		endpoint:InvokeServer("SyncConfigure", entries)
	end)
	if not ok then
		return false, tostring(err)
	end
	return true, nil
end

-- clear CommandExecutor ClassIds
local commandExecutor = workspace:WaitForChild("CommandExecutor", 15)
if commandExecutor then
	local ok, err = syncConfigure({
		{ Part = commandExecutor, RemoveClassId = 2 },
	})
	if not ok then
		warn("[sync] SyncConfigure failed: " .. err)
	end
end

