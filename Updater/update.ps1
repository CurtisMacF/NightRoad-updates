# Puts a NightRoad update in place. Started by "Update NightRoad.bat". It asks one place on the internet, Curtis's own page for this game ($Web), and nothing else; it sends nothing about you.
# If there is something newer there it is downloaded and checked. A zip dropped on the .bat, or NightRoad_update_N.zip in Downloads when GitHub can't be reached, works too.
# It checks every file in the zip, puts each one where the zip's own list says,
# and puts everything back as it was if anything goes wrong. It only ever writes inside this game folder, never takes scripts, and a program only in place of one the game already has.
# -Root and -Quiet are for the test (Dev\live\update_test.ps1).
param([Parameter(Position = 0)][string]$Zip = '', [string]$Root = '', [string]$Look = '', [string]$Web = 'https://raw.githubusercontent.com/CurtisMacF/NightRoad-updates/main', [switch]$Quiet)
$ErrorActionPreference = 'Stop'; $ProgressPreference = 'SilentlyContinue'
Add-Type -AssemblyName System.IO.Compression; Add-Type -AssemblyName System.IO.Compression.FileSystem
if (-not $Root) { $Root = Split-Path $PSScriptRoot -Parent }; $Root = [IO.Path]::GetFullPath($Root).TrimEnd('\'); $Kit = Join-Path $Root 'Updater'; $New = Join-Path $Kit 'new'; $Old = Join-Path $Kit 'old'; $Gone = Join-Path $Kit 'gone'; $Mine = Join-Path $Kit 'installed.json'
$Data = '.pak', '.utoc', '.ucas', '.txt', '.json', '.wav', '.mp3', '.ogg', '.png'; $Program = '.exe', '.dll'
$Open = $null; $Done = New-Object System.Collections.ArrayList
function Tell($T) { Write-Host "  $T" }
function Print($F) { return (Get-FileHash -LiteralPath $F -Algorithm SHA256).Hash }
function Wipe($D) { if (Test-Path -LiteralPath $D) { Remove-Item -LiteralPath $D -Recurse -Force } }
function Fetch($What, $To)
{	# 0 it is here, 22 the page has no such thing, anything else: no connection
	$By = '=https'; if ($Quiet) { $By = '=https,file' }; $How = '-s'; if ($To -like '*.part' -and -not $Quiet) { $How = '-#' }
	& curl.exe -L --fail --proto $By --proto-redir '=https' --connect-timeout 15 --retry 2 $How -o $To "$Web/$What"; $Got = $LASTEXITCODE; return $Got
}
function From-Web
{	# the newest update from the page: its path when it is downloaded, 'none' when there is nothing newer, '' when the page can't be reached
	$Note = Join-Path $Kit 'latest.json'; if (Test-Path -LiteralPath $Note) { Remove-Item -LiteralPath $Note -Force }; $R = Fetch 'latest.json' $Note
	if ($R -eq 22 -or ($R -eq 37 -and $Quiet)) { return 'none' }; if ($R -ne 0) { return '' }
	$L = Get-Content -LiteralPath $Note -Raw | ConvertFrom-Json; Remove-Item -LiteralPath $Note -Force; if ($L.game -ne 'NightRoad') { throw 'the page answered something strange. Try again later' }
	if ([int]$L.base -gt [int]$Have.base) { throw 'there is a whole new version of the game, too big for this. Ask Curtis for the link' }
	if ([int]$L.build -le [int]$Have.build) { return 'none' }
	$Get = Join-Path $Kit "NightRoad_update_$([int]$L.build).zip"; Tell ('Build {0} is out, you have {1}. Downloading {2:n0} MB...' -f [int]$L.build, [int]$Have.build, ([long]$L.size / 1MB))
	$Many = [int]$L.parts; if ($Many -lt 1 -or $Many -gt 99 -or [long]$L.size -gt 4GB) { throw 'the page answered something strange. Try again later' }
	$All = [IO.File]::Create($Get)
	try
	{	# GitHub keeps big files in pieces
		for ($i = 1; $i -le $Many; $i++)
		{
			$Bit = Join-Path $Kit 'piece.part'; if ($Many -gt 1) { Tell "Piece $i of $Many" }; if ((Fetch ('build-{0}/{1:d2}' -f [int]$L.build, $i) $Bit) -ne 0) { throw 'the download stopped half way. Start this again' }
			$B = [IO.File]::OpenRead($Bit); try { $B.CopyTo($All) } finally { $B.Dispose() }; Remove-Item -LiteralPath $Bit -Force
		}
	}
	finally { $All.Dispose() }
	if (-not (Test-Path -LiteralPath $Get) -or (Get-Item -LiteralPath $Get).Length -ne [long]$L.size -or (Print $Get) -ne [string]$L.sha) { throw 'the download did not arrive whole. Start this again' }
	return $Get
}
function Put-Back
{	# newest first: take the new file away, bring the old one back
	for ($i = $Done.Count - 1; $i -ge 0; $i--)
	{
		$D = $Done[$i]; if (Test-Path -LiteralPath $D.To) { Remove-Item -LiteralPath $D.To -Force }; if ($D.Had) { Move-Item -LiteralPath $D.Kept -Destination $D.To -Force }
	}
}
function Where-To($P)
{	# the place in this folder that a line of the list means, or an error
	if ($P -notmatch '^[A-Za-z0-9 _.()\-]+(\\[A-Za-z0-9 _.()\-]+)*$' -or $P -match '(^|\\)\.+(\\|$)' -or $P -match '[ .](\\|$)') { throw "the list has a strange file name in it: $P" }
	$To = [IO.Path]::GetFullPath((Join-Path $Root $P)); if (-not $To.StartsWith($Root + '\', [StringComparison]::OrdinalIgnoreCase)) { throw "the list points outside the game folder: $P" }
	if ($P -match '^(Updater|NightRoad\\Saved)(\\|$)') { throw "an update may not touch $P" }
	$Kind = [IO.Path]::GetExtension($To).ToLower(); if ($Data -notcontains $Kind) { if ($Program -notcontains $Kind) { throw "an update may not hold a file like $P" }; if (-not (Test-Path -LiteralPath $To -PathType Leaf)) { throw "the game has no program called $P" } }
	return $To
}
$Code = 1
try
{
	if (-not (Test-Path -LiteralPath (Join-Path $Root 'NightRoad.exe'))) { throw 'this belongs in the NightRoad folder, next to NightRoad.exe' }
	if (Test-Path -LiteralPath $Old)
	{	# the last update was cut off half way (a power cut, say): first everything goes back as it was
		foreach ($F in @(Get-ChildItem -LiteralPath $Old -Recurse -File)) { $To = Join-Path $Root $F.FullName.Substring($Old.Length + 1); if (Test-Path -LiteralPath $To) { Remove-Item -LiteralPath $To -Force }; Move-Item -LiteralPath $F.FullName -Destination $To }
		Wipe $Old; Tell 'The last update was cut off, so it was taken out again first.'
	}
	if (-not (Test-Path -LiteralPath $Mine)) { throw 'this copy does not say which version it is. Ask Curtis for the whole game' }
	$Have = Get-Content -LiteralPath $Mine -Raw | ConvertFrom-Json
	$Online = ''; if (-not $Zip) { Tell 'Looking for an update...'; $Online = From-Web; if ($Online -and $Online -ne 'none') { $Zip = $Online } }
	if (-not $Zip)
	{
		$Places = @($Look); if (-not $Look) { $Down = (Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Shell Folders').'{374DE290-123F-4565-9164-39C4925E467B}'; if (-not $Down) { $Down = Join-Path $env:USERPROFILE 'Downloads' }; $Places = @($Down, [Environment]::GetFolderPath('Desktop'), $Root, (Split-Path $Root -Parent)) }
		$All = @(foreach ($P in $Places) { if ($P -and (Test-Path -LiteralPath $P)) { Get-ChildItem -LiteralPath $P -Filter 'NightRoad_update_*.zip' -File } }); $Best = @($All | Where-Object { $_.Name -match '^NightRoad_update_(\d{1,6})( ?\(\d+\))?\.zip$' } | Sort-Object @{ Expression = { [int]($_.Name -replace '^NightRoad_update_(\d+).*$', '$1') } }, LastWriteTime)
		if ($Online -eq 'none') { $Best = @($Best | Where-Object { [int]($_.Name -replace '^NightRoad_update_(\d+).*$', '$1') -gt [int]$Have.build }) }
		if ($Best.Count -eq 0 -and $Online -eq 'none') { Tell "You have the newest version, build $($Have.build)."; exit 0 }
		if ($Best.Count -eq 0) { throw 'GitHub can''t be reached, and there is no NightRoad_update zip in your Downloads folder. Check your internet and start this again' }
		$Zip = $Best[-1].FullName
	}
	Tell "Using $([IO.Path]::GetFileName($Zip))"
	try { $Open = [IO.Compression.ZipFile]::OpenRead($Zip) } catch { throw 'the zip is broken or not finished downloading. Download it again' }
	$In = $Open.GetEntry('update.json'); if (-not $In -or $In.Length -gt 4MB) { throw 'this zip is not a NightRoad update' }
	$Read = New-Object IO.StreamReader($In.Open(), [Text.Encoding]::UTF8); try { $List = $Read.ReadToEnd() | ConvertFrom-Json } finally { $Read.Dispose() }
	if ($List.game -ne 'NightRoad' -or [int]$List.build -le 0) { throw 'this zip is not a NightRoad update' }
	if ([int]$List.base -ne [int]$Have.base) { throw "this update is for the full version $($List.base) and yours is $($Have.base). Ask Curtis for the whole game" }
	if ([int]$List.build -lt [int]$Have.build) { throw "you already have something newer: $($Have.build), and this is $($List.build)" }
	$Files = @($List.files); if ($Files.Count -eq 0 -or $Files.Count -gt 5000) { throw 'the list in the zip is empty or far too long' }

	# every line of the list is looked at before anything is touched
	$Jobs = New-Object System.Collections.ArrayList; $Need = 0; $Twice = @{}
	foreach ($F in $Files)
	{
		$P = [string]$F.path; $To = Where-To $P; if ($Twice.ContainsKey($To.ToLower())) { throw "the list has $P in it twice" }; $Twice[$To.ToLower()] = 1
		$E = $Open.GetEntry('files/' + $P.Replace('\', '/')); if (-not $E -or $E.Length -ne [long]$F.size -or [string]$F.sha -notmatch '^[0-9A-Fa-f]{64}$') { throw "$P is not whole in this zip. Download it again" }
		if ((Test-Path -LiteralPath $To -PathType Leaf) -and (Get-Item -LiteralPath $To).Length -eq [long]$F.size -and (Print $To) -eq $F.sha) { continue }      # has it already
		$null = $Jobs.Add([pscustomobject]@{ Path = $P; To = $To; Entry = $E; Sha = [string]$F.sha; New = Join-Path $New $P; Kept = Join-Path $Old $P; Had = $false }); $Need += [long]$F.size
	}
	if ($Jobs.Count -eq 0 -and [int]$Have.build -eq [int]$List.build) { Tell "You have build $($List.build) already. Nothing to do."; $Code = 0 }
	else
	{
		$Free = (New-Object IO.DriveInfo([IO.Path]::GetPathRoot($Root))).AvailableFreeSpace; if ($Free -lt $Need + 200MB) { throw ('there is not enough room: it needs {0:n0} MB free' -f (($Need + 200MB) / 1MB)) }
		$Told = $false; while (@(Get-Process -Name 'NightRoad*' -ErrorAction SilentlyContinue).Count -and -not $Quiet) { if (-not $Told) { Tell 'Close the game first. This goes on by itself when it is closed.'; $Told = $true }; Start-Sleep 2 }
		Tell ('Checking {0} files, {1:n0} MB...' -f $Jobs.Count, ($Need / 1MB)); Wipe $New
		$Mark = $null; try { $Mark = Get-Content -LiteralPath $Zip -Stream Zone.Identifier -Raw -ErrorAction Stop } catch { }
		foreach ($J in $Jobs)
		{
			$null = New-Item -ItemType Directory -Force (Split-Path $J.New); [IO.Compression.ZipFileExtensions]::ExtractToFile($J.Entry, $J.New, $true)
			if ($Mark -and $Program -contains [IO.Path]::GetExtension($J.New).ToLower()) { Set-Content -LiteralPath $J.New -Stream Zone.Identifier -Value $Mark }      # Windows goes on knowing that it was downloaded
			if (-not (Test-Path -LiteralPath $J.New) -or (Print $J.New) -ne $J.Sha) { throw "$($J.Path) did not come out of the zip whole, or Windows took it away" }
		}
		Tell 'Putting them in place...'
		foreach ($J in $Jobs)
		{
			$null = New-Item -ItemType Directory -Force (Split-Path $J.To); if (Test-Path -LiteralPath $J.To) { $null = New-Item -ItemType Directory -Force (Split-Path $J.Kept); Move-Item -LiteralPath $J.To -Destination $J.Kept; $J.Had = $true }
			$null = $Done.Add($J); Move-Item -LiteralPath $J.New -Destination $J.To
		}
		if (-not $Quiet) { Start-Sleep 3 }; foreach ($J in $Jobs) { if (-not (Test-Path -LiteralPath $J.To) -or (Print $J.To) -ne $J.Sha) { throw "$($J.Path) was changed or taken away right after it was put in" } }
		$Sizes = Join-Path $Kit 'sizes.txt'; if (Test-Path -LiteralPath $Sizes) { $L = @(Get-Content -LiteralPath $Sizes | ForEach-Object { $P = ($_ -split ' ', 2)[1]; if ($P -and (Test-Path -LiteralPath (Join-Path $Root $P))) { "$((Get-Item -LiteralPath (Join-Path $Root $P)).Length) $P" } }); [IO.File]::WriteAllLines($Sizes, [string[]]$L) }
		[IO.File]::WriteAllText($Mine, ([pscustomobject]@{ base = [int]$List.base; build = [int]$List.build } | ConvertTo-Json)); $Done.Clear(); if (Test-Path -LiteralPath $Old) { Wipe $Gone; Rename-Item -LiteralPath $Old 'gone'; Wipe $Gone }; Wipe $New
		Tell "Done. You are on build $($List.build). Start NightRoad as usual."; $Code = 0
	}
}
catch
{
	$Why = $_.Exception.Message; try { Put-Back; if ((Test-Path -LiteralPath $Old) -and @(Get-ChildItem -LiteralPath $Old -Recurse -File).Count) { throw 'left over' }; Wipe $Old; Wipe $New; $After = 'Nothing in your game was changed.' } catch { $After = 'Some files could not be put back. Do not start the game; send Curtis a picture of this.' }
	Write-Host ''; Tell "The update did not go in: $Why."; Tell $After; Tell 'If Windows or your antivirus stopped a file, leave it stopped and tell Curtis. Do not switch anything off.'
}
finally { if ($Open) { $Open.Dispose() }; if ($Online -and $Online -ne 'none' -and (Test-Path -LiteralPath $Online)) { Remove-Item -LiteralPath $Online -Force -ErrorAction SilentlyContinue } }
exit $Code
