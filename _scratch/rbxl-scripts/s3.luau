--[[
		Thank you for using UniversalSynSaveInstance (Join to Copy Games) https://discord.gg/wx4ThpAsmw

		!! GETHIDDENPROPERTY ISSUES !!
		Your executor's gethiddenproperty couldn't read these types, so data may be missing or wrong.
		Tell your executor's developers. Affected types:
				Failed reads: ["AssetContentMap","NetAssetRef","OptionalCoordinateFrame"]

		ServerStorage, ServerScriptService and Server Scripts are IMPOSSIBLE to save because of FilteringEnabled.

		Images, meshes, textures, sounds etc. failed to load or look invisible? Those assets are private. Try https://github.com/kartFr/Asset-Reuploader or similar.

		Player doesn't spawn? Move or delete the scripts in StarterPlayer, then run game:GetService("Players").CharacterAutoLoads = true
		Use "Play Here" instead of "Play" to spawn where your Camera is.

		GUI missing from StarterGui? Save again with IsolatePlayers = true, then check Players/<LocalPlayer>/PlayerGui.

		Chat broken? Delete everything in TextChatService/Chat, or run game:GetService("Chat"):ClearAllChildren() game:GetService("TextChatService"):ClearAllChildren()

		Union/MeshPart collisions broken? Run this in the Studio Command Bar:


		local C = game:GetService("CoreGui")
		local E = Enum.CollisionFidelity:GetEnumItems()
		local O = {}

		for _, v in game:GetDescendants() do
			if v:IsA("TriangleMeshPart") and not v:IsDescendantOf(C) then
				local c = v.CollisionFidelity
				O[v] = c
				v.CollisionFidelity = E[1] ~= c and E[1] or E[2]
			end
		end

		for v, c in O do
			v.CollisionFidelity = c
		end
		print("Done")

		Camera stuck? Run this in the Studio Command Bar:

		workspace.CurrentCamera.CameraType = Enum.CameraType.Fixed

		Or destroy the Camera.

		Settings:
		{"SavePlayerCharacters":false,"CompressionLevel":9,"Callback":false,"ShowStatus":true,"IgnoreDefaultPlayerScripts":false,"NilInstancesFixes":{"BaseWrap":null,"Animator":null,"Attachment":null,"PackageLink":null,"AdPortal":null},"IgnoreList":["CoreGui","CorePackages"],"__DEBUG_MODE":false,"KillAllScripts":false,"OptionsAliasesInverse":{"SkipScripts":"Decompile","DisableCompression":"CompressionMode","KeepCameraType":"RepairCameraType","noscripts":"Decompile","XML":"Binary","RemovePlayers":"IsolatePlayers","NoDecompile":"Decompile","Overwrite":"AvoidFileOverwrite","PreservePackageLinks":"RemovePackageLinks","RemovePlayerCharacters":"SavePlayerCharacters","FileNameSpaces":"UnderscoreFileNames","PreserveCameraType":"RepairCameraType","NullifyScripts":"Decompile"},"OptionsAliases":{"DecompilerTimeout":"DecompileTimeout","Path":"FilePath","SavePlayersData":"IsolatePlayers","ClassIgnoreList":"IgnoreList","Blacklist":"IgnoreList","IgnoreRobloxPlayerScripts":"IgnoreDefaultPlayerScripts","EmbedBytecode":"SaveBytecode","ScriptDecompile":"Decompile","StatusText":"ShowStatus","NoXML":"Binary","Compress":"CompressionMode","IgnoreInstances":"IgnoreList","AnonymousMode":"Anonymous","SaveStarterPlayer":"IsolateStarterPlayer","Compression":"CompressionMode","Decompiler":"Decompile","IgnoreClasses":"IgnoreList","SaveModel":"Object","DecompileScripts":"Decompile","timeout":"DecompileTimeout","Verbose":"__DEBUG_MODE","Progress":"ShowStatus","IgnoreProperty":"IgnoreProperties","SavePlayers":"IsolatePlayers","Status":"ShowStatus","ResetCameraType":"RepairCameraType","FixCameraType":"RepairCameraType","SaveScripts":"Decompile","Clipboard":"CopyToClipboard","InstancesBlacklist":"IgnoreList","IsolatePlayerGui":"IsolateLocalPlayer","UseDecompiler":"Decompile","SaveAsBinary":"Binary","SaveNonCreatable":"SaveNotCreatable","IgnoreDefaultProps":"IgnoreDefaultProperties","Debug":"__DEBUG_MODE","SaveNilInstances":"NilInstances","Root":"Object","LocalPlayer":"IsolateLocalPlayer","FileName":"FilePath","SaveLocalPlayer":"IsolateLocalPlayer","SaveCharacters":"SavePlayerCharacters","SavePlayerGui":"IsolateLocalPlayer","Players":"IsolatePlayers","InstanceIgnoreList":"IgnoreList","Model":"Object","SaveNil":"NilInstances","IgnoreArchivable":"IgnoreNotArchivable","ShowProgress":"ShowStatus"},"DecompileJobless":false,"IgnoreSpecialProperties":false,"Binary":true,"Decompile":true,"RepairCameraType":false,"IgnoreNotArchivable":true,"RemovePackageLinks":false,"RecoverScriptsFromAssets":true,"DecompileIgnore":["TextChatService"],"MaxDepth":1000,"BoostFPS":false,"IsModel":false,"NilInstances":false,"TreatUnionsAsParts":false,"IsolatePlayers":false,"RiskyServicesDisabled":{"Reflection":false,"Encoding":false,"UGC":true},"ExtraInstances":[],"NotCreatableFixes":["","AdvancedDragger","AnimationTrack","Dragger","Player","PlayerGui","PlayerMouse","PlayerScripts","ScreenshotHud","StudioData","TextChatMessage","TextSource","TouchTransmitter","Translator"],"ReadMe":true,"IgnoreProperties":[],"IsolateStarterPlayer":false,"SharedBinaryStrings":false,"IsolateLocalPlayerCharacter":false,"DecompileTimeout":10,"ShutdownWhenDone":false,"AlternativeWritefile":true,"mode":"optimized","SaveCacheInterval":56320,"UnderscoreFileNames":false,"SourceCache":false,"BytecodeTimeout":3,"FilePath":false,"CompressionMode":"zstd","Anonymous":false,"IgnoreDefaultProperties":true,"Object":false,"IgnorePropertiesOfNotScriptsOnScriptsMode":false,"AvoidFileOverwrite":true,"SaveNotCreatable":false,"IsolateLocalPlayer":false,"SafeMode":false,"AntiIdle":true,"CopyToClipboard":false,"SaveBytecode":false,"scriptcache":true}

		Elapsed time: 3.027117 seconds                           
		Date (UTC): 9 December 2026 01:40:49 PlaceId: 17341382599 PlaceVersion: 2688 Client Version: 2.748.1527 Platform: Android Executor: Delta 1.1.748.1527 arm64
]]