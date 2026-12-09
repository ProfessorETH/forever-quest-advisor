param(
    [Parameter(Mandatory)] [string] $Archive,
    [Parameter(Mandatory)] [ValidatePattern('^v[0-9]+\.[0-9]+\.[0-9]+(?:-[A-Za-z0-9.-]+)?$')] [string] $Tag,
    [Parameter(Mandatory)] [ValidatePattern('^[0-9]+$')] [string] $ProjectId
)

$ErrorActionPreference = 'Stop'
if (-not $env:CF_API_TOKEN) { throw 'Set the CF_API_TOKEN Actions secret before publishing to CurseForge.' }
$version = $Tag.Substring(1)
$file = Get-Item -LiteralPath $Archive
if ($file.Name -ne "ForeverQuestAdvisor-$version-forever.zip") {
    throw 'The CurseForge archive must match the release tag.'
}
$releaseType = if ($version -match '-') { 'beta' } else { 'release' }
$metadata = @{
    displayName = "Forever Quest Advisor $version"
    changelog = Get-Content -Raw -Encoding utf8 -LiteralPath (Join-Path $PSScriptRoot 'CHANGELOG.md')
    changelogType = 'markdown'
    gameVersionNames = @('1.60.1')
    releaseType = $releaseType
} | ConvertTo-Json -Compress

$upload = @{
    Method = 'Post'
    Uri = "https://wow.curseforge.com/api/projects/$ProjectId/upload-file"
    Headers = @{ 'X-Api-Token' = $env:CF_API_TOKEN }
    Form = @{ metadata = $metadata; file = $file }
    MaximumRedirection = 0
}
$response = Invoke-RestMethod @upload
if (-not $response.id) { throw 'CurseForge did not return a file ID.' }
Write-Output "CurseForge accepted file $($response.id) for project $ProjectId."
