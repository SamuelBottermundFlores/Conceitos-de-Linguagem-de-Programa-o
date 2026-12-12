#include <cstdint>
#include <fstream>
#include <iostream>
#include <string>

struct Counts {
    std::uint64_t lines = 0;
    std::uint64_t words = 0;
    std::uint64_t characters = 0;
};

bool isWhitespace(unsigned char c) {
    return c == 0x20 || (c >= 0x09 && c <= 0x0D);
}

bool countCharacters(const std::string& text, std::uint64_t& count) {
    count = 0;
    for (std::size_t i = 0; i < text.size();) {
        unsigned char first = static_cast<unsigned char>(text[i]);
        std::size_t length;
        std::uint32_t point;
        std::uint32_t minimum = 0;

        if (first <= 0x7F) {
            length = 1;
            point = first;
        } else if ((first & 0xE0) == 0xC0) {
            length = 2;
            point = first & 0x1F;
            minimum = 0x80;
        } else if ((first & 0xF0) == 0xE0) {
            length = 3;
            point = first & 0x0F;
            minimum = 0x800;
        } else if ((first & 0xF8) == 0xF0) {
            length = 4;
            point = first & 0x07;
            minimum = 0x10000;
        } else {
            return false;
        }

        if (i + length > text.size()) return false;
        for (std::size_t j = 1; j < length; ++j) {
            unsigned char next = static_cast<unsigned char>(text[i + j]);
            if ((next & 0xC0) != 0x80) return false;
            point = (point << 6) | (next & 0x3F);
        }
        if (point < minimum || (point >= 0xD800 && point <= 0xDFFF) ||
            point > 0x10FFFF) return false;

        ++count;
        i += length;
    }
    return true;
}

std::uint64_t countWords(const std::string& line) {
    std::uint64_t words = 0;
    bool insideWord = false;
    for (unsigned char c : line) {
        if (isWhitespace(c)) {
            insideWord = false;
        } else if (!insideWord) {
            ++words;
            insideWord = true;
        }
    }
    return words;
}

bool processFile(const std::string& path, Counts& totals) {
    std::ifstream input(path, std::ios::binary);
    if (!input) {
        std::cout << "ERRO | tipo=ABERTURA | arquivo=" << path
                  << " | diagnostico=ifstream-nao-abriu\n";
        return false;
    }

    Counts counts;
    std::string line;
    while (std::getline(input, line)) {
        ++counts.lines;
        if (!line.empty() && line.back() == '\r') line.pop_back();

        std::uint64_t characters;
        if (!countCharacters(line, characters)) {
            std::cout << "ERRO | tipo=LEITURA | arquivo=" << path
                      << " | linha=" << counts.lines
                      << " | diagnostico=UTF-8-invalido\n";
            return false;
        }
        if (line.find("#ERRO#") != std::string::npos) {
            std::cout << "ERRO | tipo=MARCADOR | arquivo=" << path
                      << " | linha=" << counts.lines
                      << " | diagnostico=#ERRO#\n";
            return false;
        }

        counts.characters += characters;
        counts.words += countWords(line);
    }

    if (input.bad()) {
        std::cout << "ERRO | tipo=LEITURA | arquivo=" << path
                  << " | linha=" << counts.lines + 1
                  << " | diagnostico=erro-de-leitura\n";
        return false;
    }

    std::cout << "OK | arquivo=" << path << " | linhas=" << counts.lines
              << " | palavras=" << counts.words
              << " | caracteres=" << counts.characters << '\n';
    totals.lines += counts.lines;
    totals.words += counts.words;
    totals.characters += counts.characters;
    return true;
}

int main(int argc, char* argv[]) {
    if (argc < 2) {
        std::cerr << "USO: text-report-cpp <arquivo1> [arquivo2 ...]\n";
        return 2;
    }

    Counts totals;
    std::uint64_t successfulFiles = 0;
    bool hadError = false;
    for (int i = 1; i < argc; ++i) {
        if (processFile(argv[i], totals)) {
            ++successfulFiles;
        } else {
            hadError = true;
        }
    }

    std::cout << "TOTAIS | arquivos_sucesso=" << successfulFiles
              << " | linhas=" << totals.lines
              << " | palavras=" << totals.words
              << " | caracteres=" << totals.characters << '\n';
    return hadError ? 1 : 0;
}
