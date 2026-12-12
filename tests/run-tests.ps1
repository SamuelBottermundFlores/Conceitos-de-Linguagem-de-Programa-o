$ErrorActionPreference = "Stop"

$root = Split-Path -Parent $PSScriptRoot
Set-Location $root

$build = Join-Path $root "build"
$javaBuild = Join-Path $build "java"
$results = Join-Path $root "test-results"
New-Item -ItemType Directory -Force -Path $build, $javaBuild, $results | Out-Null
$cppCompiler = $env:CXX
if ([string]::IsNullOrWhiteSpace($cppCompiler)) {
    $cppCompiler = "g++"
}
if ([System.IO.Path]::IsPathRooted($cppCompiler) -and (Test-Path $cppCompiler)) {
    $compilerDirectory = Split-Path -Parent $cppCompiler
    $env:PATH = "$compilerDirectory;$env:PATH"
}

$javaHome = $env:JAVA_HOME
if ([string]::IsNullOrWhiteSpace($javaHome) -or
    -not (Test-Path (Join-Path $javaHome "bin/javac.exe"))) {
    $installedJdk = Get-ChildItem -Path (Join-Path $env:ProgramFiles "Java/jdk*") -Directory -ErrorAction SilentlyContinue |
        Where-Object { Test-Path (Join-Path $_.FullName "bin/javac.exe") } |
        Sort-Object -Property Name -Descending |
        Select-Object -First 1
    if ($installedJdk) {
        $javaHome = $installedJdk.FullName
    }
}
if ([string]::IsNullOrWhiteSpace($javaHome) -or
    -not (Test-Path (Join-Path $javaHome "bin/javac.exe")) -or
    -not (Test-Path (Join-Path $javaHome "bin/java.exe"))) {
    throw "Configure JAVA_HOME para um JDK 11 ou superior."
}
$javac = Join-Path $javaHome "bin/javac.exe"
$java = Join-Path $javaHome "bin/java.exe"

$invalidBytes = [byte[]](0x41, 0xC3, 0x28, 0x0A)
[System.IO.File]::WriteAllBytes(
    (Join-Path $root "test-data/invalid-utf8.txt"), $invalidBytes)
[System.IO.File]::WriteAllBytes(
    (Join-Path $root "test-data/empty.txt"), [byte[]]@())
$crlfText = "um" + [char]9 + "texto" + [char]13 + [char]10 + "segunda linha" + [char]13 + [char]10
[System.IO.File]::WriteAllBytes(
    (Join-Path $root "test-data/crlf.txt"),
    [System.Text.Encoding]::UTF8.GetBytes($crlfText))

& $cppCompiler -std=c++17 -Wall -Wextra -Wpedantic (Join-Path $root "cpp/main.cpp") -o (Join-Path $build "text-report-cpp.exe")
if ($LASTEXITCODE -ne 0) {
    throw "Falha ao compilar a implementacao C++."
}

& $javac -encoding UTF-8 -d $javaBuild (Join-Path $root "java/src/Main.java")
if ($LASTEXITCODE -ne 0) {
    throw "Falha ao compilar a implementacao Java."
}

$mixedArguments = @(
    "test-data/valid.txt",
    "test-data/unicode.txt",
    "test-data/empty.txt",
    "test-data/blank-lines.txt",
    "test-data/crlf.txt",
    "test-data/nao-existe.txt",
    "test-data/contains-marker.txt",
    "test-data/after-error.txt"
)
$invalidArguments = @("test-data/invalid-utf8.txt", "test-data/after-error.txt")

function Save-Run($name, $arguments, $expectedKinds) {
    $cppOutput = & (Join-Path $build "text-report-cpp.exe") @arguments 2>&1
    $cppExitCode = $LASTEXITCODE
    $javaOutput = & $java -cp $javaBuild Main @arguments 2>&1
    $javaExitCode = $LASTEXITCODE

    $cppText = ($cppOutput | ForEach-Object { "$_" }) -join [Environment]::NewLine
    $javaText = ($javaOutput | ForEach-Object { "$_" }) -join [Environment]::NewLine
    $encoding = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText(
        (Join-Path $results "$name-cpp.txt"),
        $cppText + [Environment]::NewLine, $encoding)
    [System.IO.File]::WriteAllText(
        (Join-Path $results "$name-java.txt"),
        $javaText + [Environment]::NewLine, $encoding)

    $cppSummary = [regex]::Match($cppText, "(?m)^TOTAIS \|.*$").Value
    $javaSummary = [regex]::Match($javaText, "(?m)^TOTAIS \|.*$").Value
    if ([string]::IsNullOrEmpty($cppSummary) -or $cppSummary -ne $javaSummary) {
        throw "Totais divergentes no cenario $name."
    }

    $cppSuccesses = [regex]::Matches($cppText, "(?m)^OK \|.*$")
    $javaSuccesses = [regex]::Matches($javaText, "(?m)^OK \|.*$")
    if ($cppSuccesses.Count -ne $javaSuccesses.Count) {
        throw "Quantidade de arquivos validos divergente no cenario $name."
    }
    for ($index = 0; $index -lt $cppSuccesses.Count; $index++) {
        if ($cppSuccesses[$index].Value -ne $javaSuccesses[$index].Value) {
            throw "Contagem divergente no cenario $name."
        }
    }

    $cppKinds = [regex]::Matches($cppText, "(?m)^ERRO \| tipo=([A-Z]+)")
    $javaKinds = [regex]::Matches($javaText, "(?m)^ERRO \| tipo=([A-Z]+)")
    if ($cppKinds.Count -ne $javaKinds.Count) {
        throw "Quantidade de erros divergente no cenario $name."
    }
    for ($index = 0; $index -lt $cppKinds.Count; $index++) {
        if ($cppKinds[$index].Groups[1].Value -ne $javaKinds[$index].Groups[1].Value) {
            throw "Categoria de erro divergente no cenario $name."
        }
    }
    $actualKinds = @($cppKinds | ForEach-Object { $_.Groups[1].Value })
    if (($actualKinds -join ",") -ne ($expectedKinds -join ",")) {
        throw "Categorias de erro inesperadas no cenario $name."
    }

    if ($cppExitCode -ne 1 -or $javaExitCode -ne 1) {
        throw "O cenario $name deve retornar codigo 1 nas duas linguagens."
    }
    return $cppSummary
}

$mixedSummary = Save-Run "cenario-misto" $mixedArguments @("ABERTURA", "MARCADOR")
if ($mixedSummary -ne "TOTAIS | arquivos_sucesso=6 | linhas=8 | palavras=16 | caracteres=84") {
    throw "Totais inesperados no cenario misto: $mixedSummary"
}

$invalidSummary = Save-Run "utf8-invalido" $invalidArguments @("LEITURA")
if ($invalidSummary -ne "TOTAIS | arquivos_sucesso=1 | linhas=1 | palavras=2 | caracteres=9") {
    throw "Totais inesperados no cenario UTF-8 invalido: $invalidSummary"
}

$cppNoArgs = & (Join-Path $build "text-report-cpp.exe") 2>&1
$cppNoArgsExit = $LASTEXITCODE
$javaNoArgs = & $java -cp $javaBuild Main 2>&1
$javaNoArgsExit = $LASTEXITCODE
if ($cppNoArgsExit -ne 2 -or $javaNoArgsExit -ne 2) {
    throw "O caso sem argumentos deve retornar codigo 2 nas duas linguagens."
}
$encoding = New-Object System.Text.UTF8Encoding($false)
[System.IO.File]::WriteAllText(
    (Join-Path $results "sem-argumentos-cpp.txt"),
    (($cppNoArgs | ForEach-Object { "$_" }) -join [Environment]::NewLine) + [Environment]::NewLine,
    $encoding)
[System.IO.File]::WriteAllText(
    (Join-Path $results "sem-argumentos-java.txt"),
    (($javaNoArgs | ForEach-Object { "$_" }) -join [Environment]::NewLine) + [Environment]::NewLine,
    $encoding)

Write-Output "Cenarios executados e comparados:"
Write-Output "  misto: $mixedSummary"
Write-Output "  UTF-8 invalido: $invalidSummary"
Write-Output "  sem argumentos: codigo 2 nas duas linguagens"
Write-Output "Saidas integrais gravadas em test-results/."
