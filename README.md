# Trabalho final — Conceitos de Linguagens de Programação

Comparação de RAII em C++ e try-with-resources em Java, com processamento de arquivos textuais.

## Arquivos da entrega

- README.md: instruções de compilação, execução e reprodução dos testes.
- cpp/main.cpp: implementação C++17 com RAII e std::ifstream.
- java/src/Main.java: implementação Java com AutoCloseable e try-with-resources.
- output/pdf/relatorio-final-clp.pdf: relatório exigido, com os códigos completos nos anexos.
- test-data/after-error.txt: arquivo válido processado depois de um erro.
- test-data/blank-lines.txt: caso para contagem de linhas vazias.
- test-data/contains-marker.txt: caso com a sequência #ERRO#.
- test-data/unicode.txt: caso para contagem de caracteres Unicode.
- test-data/valid.txt: caso normal de processamento bem-sucedido.
- tests/run-tests.ps1: compila as duas versões, gera entradas vazias, CRLF e UTF-8 inválido, executa os mesmos casos e compara as saídas.

## Compilar e executar

Requisitos: GCC com C++17, JDK 11 ou superior e PowerShell. No Windows, configure o caminho do GCC do MSYS2:

~~~powershell
$env:CXX = "C:\msys64\ucrt64\bin\g++.exe"
.\tests\run-tests.ps1
~~~

Para executar manualmente, a partir da raiz do projeto:

~~~powershell
New-Item -ItemType Directory -Force build, build/java | Out-Null
& $env:CXX -std=c++17 cpp/main.cpp -o build/text-report-cpp.exe
javac -encoding UTF-8 -d build/java java/src/Main.java

.\build\text-report-cpp.exe test-data/valid.txt
java -cp build/java Main test-data/valid.txt
~~~

O programa retorna 0 se todos os arquivos forem processados, 1 se algum falhar e 2 quando não recebe argumentos.

O script compara as saídas e as grava em test-results/ ao ser executado.

## Repositório

[SamuelBottermundFlores/Conceitos-de-Linguagem-de-Programa-o](https://github.com/SamuelBottermundFlores/Conceitos-de-Linguagem-de-Programa-o)

Trabalho individual de Samuel Bottermund Flores.
