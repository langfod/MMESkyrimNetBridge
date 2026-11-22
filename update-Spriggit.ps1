

$externalToolsPath = "external-tools"

# Load in template default variables
. .\Build_Config_Template.ps1

# Load in local variable overides
if (Test-Path .\Build_Config_Local.ps1) {
    . .\Build_Config_Local.ps1
}

$sprigget_url = "https://github.com/Mutagen-Modding/Spriggit/releases/latest/download/SpriggitCLI.zip"
#& curl -L https://github.com/Mutagen-Modding/Spriggit/releases/latest/download/SpriggitCLI.zip -o "$externalToolsPath/SpriggitCLI.zip"
if (-not (Test-Path "$externalToolsPath")) {
    mkdir "$externalToolsPath"
}
    try {
        # Download the file
        Invoke-WebRequest -Uri $sprigget_url -OutFile "$externalToolsPath/SpriggitCLI.zip" -UseBasicParsing
        #extract the downloaded archive
        if (Test-Path "$externalToolsPath/SpriggitCLI.zip") {
            if (Test-Path "$externalToolsPath/SpriggitCLI") {
                rd /q /s "$externalToolsPath/SpriggitCLI"
            }
            mkdir "$externalToolsPath/SpriggitCLI"
            tar -xf "$externalToolsPath/SpriggitCLI.zip" -C "$externalToolsPath/SpriggitCLI"
        }

    } catch {
        Write-Host " Error processing Spriggit: $_" -ForegroundColor Red
        if (Test-Path "$externalToolsPath/SpriggitCLI.zip") {
            Remove-Item "$externalToolsPath/SpriggitCLI.zip" -Force -ErrorAction SilentlyContinue
        }
        throw
    }

