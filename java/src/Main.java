import java.io.BufferedReader;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.InvalidPathException;
import java.nio.file.Paths;

public class Main {
    private static class Counts {
        long lines;
        long words;
        long characters;
    }

    private static boolean isWhitespace(char c) {
        return c == ' ' || (c >= '\t' && c <= '\r');
    }

    private static long countWords(String line) {
        long words = 0;
        boolean insideWord = false;
        for (int i = 0; i < line.length(); i++) {
            if (isWhitespace(line.charAt(i))) {
                insideWord = false;
            } else if (!insideWord) {
                words++;
                insideWord = true;
            }
        }
        return words;
    }

    private static void printError(
            String type, String path, long line, String diagnostic) {
        System.out.print("ERRO | tipo=" + type + " | arquivo=" + path);
        if (line > 0) System.out.print(" | linha=" + line);
        System.out.println(" | diagnostico=" + diagnostic);
    }

    private static boolean processFile(String path, Counts totals) {
        Counts counts = new Counts();
        long currentLine = 0;
        boolean opened = false;

        try {
            try (BufferedReader reader = Files.newBufferedReader(
                    Paths.get(path), StandardCharsets.UTF_8)) {
                opened = true;
                String line;
                while ((line = reader.readLine()) != null) {
                    currentLine++;
                    if (line.contains("#ERRO#")) {
                        printError("MARCADOR", path, currentLine, "#ERRO#");
                        return false;
                    }
                    counts.lines++;
                    counts.characters += line.codePointCount(0, line.length());
                    counts.words += countWords(line);
                }
            }

            System.out.printf(
                    "OK | arquivo=%s | linhas=%d | palavras=%d | caracteres=%d%n",
                    path, counts.lines, counts.words, counts.characters);
            totals.lines += counts.lines;
            totals.words += counts.words;
            totals.characters += counts.characters;
            return true;
        } catch (InvalidPathException exception) {
            printError("ABERTURA", path, 0, "InvalidPathException");
        } catch (IOException exception) {
            String type = opened ? "LEITURA" : "ABERTURA";
            long errorLine = opened ? currentLine + 1 : 0;
            printError(type, path, errorLine,
                    exception.getClass().getSimpleName());
        }
        return false;
    }

    public static void main(String[] args) {
        if (args.length == 0) {
            System.err.println("USO: java Main <arquivo1> [arquivo2 ...]");
            System.exit(2);
        }

        Counts totals = new Counts();
        long successfulFiles = 0;
        boolean hadError = false;
        for (String path : args) {
            if (processFile(path, totals)) {
                successfulFiles++;
            } else {
                hadError = true;
            }
        }

        System.out.printf(
                "TOTAIS | arquivos_sucesso=%d | linhas=%d | palavras=%d | caracteres=%d%n",
                successfulFiles, totals.lines, totals.words, totals.characters);
        if (hadError) System.exit(1);
    }
}
