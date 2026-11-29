package architecture_test

import (
	"bufio"
	"go/ast"
	"go/parser"
	"go/token"
	"os"
	"path/filepath"
	"strings"
	"testing"
)

type fileImport struct {
	file     string
	pkgPath  string
	imported string
}

func findRootDir(t *testing.T) string {
	t.Helper()
	wd, err := os.Getwd()
	if err != nil {
		t.Fatalf("No se pudo obtener el directorio de trabajo: %v", err)
	}
	curr := wd
	for {
		if _, err := os.Stat(filepath.Join(curr, "go.mod")); err == nil {
			return curr
		}
		parent := filepath.Dir(curr)
		if parent == curr {
			t.Fatalf("No se encontró go.mod en la jerarquía superior desde %s", wd)
		}
		curr = parent
	}
}

func getModulePrefix(t *testing.T, rootDir string) string {
	t.Helper()
	modPath := filepath.Join(rootDir, "go.mod")
	file, err := os.Open(modPath)
	if err != nil {
		t.Fatalf("No se pudo abrir %s: %v", modPath, err)
	}
	defer file.Close()

	scanner := bufio.NewScanner(file)
	for scanner.Scan() {
		line := strings.TrimSpace(scanner.Text())
		if strings.HasPrefix(line, "module ") {
			parts := strings.Fields(line)
			if len(parts) >= 2 {
				return parts[1]
			}
		}
	}
	if err := scanner.Err(); err != nil {
		t.Fatalf("Error leyendo %s: %v", modPath, err)
	}
	t.Fatalf("No se encontró directiva 'module' válida en %s", modPath)
	return ""
}

func collectImports(t *testing.T, rootDir string) []fileImport {
	t.Helper()
	var imports []fileImport
	fset := token.NewFileSet()

	err := filepath.Walk(rootDir, func(path string, info os.FileInfo, err error) error {
		if err != nil {
			return err
		}
		if info.IsDir() {
			name := info.Name()
			if name == ".git" || name == "vendor" || name == "tests" || name == "docs" || name == "bin" {
				return filepath.SkipDir
			}
			return nil
		}
		if !strings.HasSuffix(path, ".go") || strings.HasSuffix(path, "_test.go") {
			return nil
		}

		relPath, err := filepath.Rel(rootDir, path)
		if err != nil {
			return err
		}
		relPath = filepath.ToSlash(relPath)

		node, err := parser.ParseFile(fset, path, nil, parser.ImportsOnly)
		if err != nil {
			t.Fatalf("Error analizando sintaxis Go en %s: %v", relPath, err)
		}

		for _, imp := range node.Imports {
			cleanImport := strings.Trim(imp.Path.Value, `"`)
			imports = append(imports, fileImport{
				file:     relPath,
				pkgPath:  filepath.ToSlash(filepath.Dir(relPath)),
				imported: cleanImport,
			})
		}
		return nil
	})

	if err != nil {
		t.Fatalf("Error recopilando imports: %v", err)
	}
	return imports
}

func TestArchitecture_HexagonalBoundaries(t *testing.T) {
	rootDir := findRootDir(t)
	modulePrefix := getModulePrefix(t, rootDir)
	imports := collectImports(t, rootDir)

	t.Run("Barrera 1: Pureza Absoluta de Capa Dominio (internal/domain)", func(t *testing.T) {
		allowedStandard := map[string]bool{
			"cmp":            true,
			"container/heap": true,
			"container/list": true,
			"context":        true,
			"errors":         true,
			"fmt":            true,
			"math":           true,
			"regexp":         true,
			"slices":         true,
			"sort":           true,
			"strconv":        true,
			"strings":        true,
			"sync":           true,
			"sync/atomic":    true,
			"time":           true,
			"unicode":        true,
			"unicode/utf8":   true,
		}

		for _, imp := range imports {
			if !strings.HasPrefix(imp.file, "internal/domain") {
				continue
			}

			// Paquetes internos del módulo
			if strings.HasPrefix(imp.imported, modulePrefix) {
				if !strings.HasPrefix(imp.imported, modulePrefix+"/internal/domain") {
					t.Errorf("[BARRERA 1] Fuga en Dominio: %s importa paquete fuera de domain: %s", imp.file, imp.imported)
				}
				continue
			}

			// Librerías externas de terceros (contienen '.')
			if strings.Contains(imp.imported, ".") {
				t.Errorf("[BARRERA 1] Librería externa prohibida en Dominio: %s importa %s", imp.file, imp.imported)
				continue
			}

			// Paquetes estándar de Go
			if !allowedStandard[imp.imported] {
				t.Errorf("[BARRERA 1] Paquete estándar no puro en Dominio: %s importa %s", imp.file, imp.imported)
			}
		}
	})

	t.Run("Barrera 2: Aislamiento de Puertos (internal/ports)", func(t *testing.T) {
		for _, imp := range imports {
			if !strings.HasPrefix(imp.file, "internal/ports") {
				continue
			}

			if strings.HasPrefix(imp.imported, modulePrefix+"/internal/adapters") ||
				strings.HasPrefix(imp.imported, modulePrefix+"/internal/presentation") ||
				strings.HasPrefix(imp.imported, modulePrefix+"/internal/bootstrap") {
				t.Errorf("[BARRERA 2] Fuga en Puertos: %s no puede depender de capas exteriores: %s", imp.file, imp.imported)
			}
		}
	})

	t.Run("Barrera 3: Segregación Estricta de Puertos (SOLID Interface Segregation Principle)", func(t *testing.T) {
		portsDir := filepath.Join(rootDir, "internal", "ports")
		if _, err := os.Stat(portsDir); os.IsNotExist(err) {
			return
		}
		fset := token.NewFileSet()

		err := filepath.Walk(portsDir, func(path string, info os.FileInfo, err error) error {
			if err != nil || info.IsDir() || !strings.HasSuffix(path, ".go") || strings.HasSuffix(path, "_test.go") {
				return nil
			}

			node, parseErr := parser.ParseFile(fset, path, nil, 0)
			if parseErr != nil {
				t.Fatalf("Error analizando AST en puerto %s: %v", path, parseErr)
			}

			for _, decl := range node.Decls {
				genDecl, ok := decl.(*ast.GenDecl)
				if !ok || genDecl.Tok != token.TYPE {
					continue
				}
				for _, spec := range genDecl.Specs {
					typeSpec, ok := spec.(*ast.TypeSpec)
					if !ok {
						continue
					}
					if iface, ok := typeSpec.Type.(*ast.InterfaceType); ok {
						methodCount := len(iface.Methods.List)
						if methodCount > 8 {
							t.Errorf("[BARRERA 3] Interfaz %s excede umbral ISP con %d métodos (máximo permitido: 8)", typeSpec.Name.Name, methodCount)
						}
					}
				}
			}
			return nil
		})
		if err != nil {
			t.Fatalf("Error recorriendo internal/ports: %v", err)
		}
	})

	t.Run("Barrera 4: Cortafuegos de Terminal (Headless M2M vs TUI Interactiva)", func(t *testing.T) {
		for _, imp := range imports {
			// 1. Headless json y plain NO deben importar UI interactiva (bubbletea, huh)
			isHeadless := strings.HasPrefix(imp.file, "internal/presentation/json") ||
				strings.HasPrefix(imp.file, "internal/presentation/plain")

			if isHeadless {
				if strings.Contains(imp.imported, "github.com/charmbracelet/bubbletea") ||
					strings.Contains(imp.imported, "github.com/charmbracelet/huh") {
					t.Errorf("[BARRERA 4] Violación de Cortafuegos M2M: %s importa componente TUI interactivo: %s", imp.file, imp.imported)
				}
			}

			// 2. Sobre de Errores (ResponseEnvelope) debe ser M2M agnóstico
			if strings.HasPrefix(imp.file, "internal/presentation/errors") {
				if strings.Contains(imp.imported, "github.com/charmbracelet") {
					t.Errorf("[BARRERA 4] Violación de Envelope M2M: %s no debe depender de bibliotecas TUI: %s", imp.file, imp.imported)
				}
				if strings.HasPrefix(imp.imported, modulePrefix+"/internal/adapters") {
					t.Errorf("[BARRERA 4] Violación de Envelope M2M: %s no debe depender de adapters: %s", imp.file, imp.imported)
				}
			}

			// 3. Adaptadores no deben depender de capas de presentación
			if strings.HasPrefix(imp.file, "internal/adapters") {
				if strings.HasPrefix(imp.imported, modulePrefix+"/internal/presentation") {
					t.Errorf("[BARRERA 4] Fuga en Adaptador: %s no puede depender de presentación: %s", imp.file, imp.imported)
				}
			}
		}
	})

	t.Run("Barrera 5: Invariante Zero-CGO (Wazero Pure-Go SQLite)", func(t *testing.T) {
		for _, imp := range imports {
			if strings.Contains(imp.imported, "github.com/mattn/go-sqlite3") {
				t.Errorf("[BARRERA 5] Violación Zero-CGO: %s importa mattn/go-sqlite3 (requiere CGO). Use ncruces/go-sqlite3 o modernc.org/sqlite", imp.file)
			}
		}
	})

	t.Run("Barrera 6: Blindaje Anti-Evasión (Prohibidos comentarios de bypass)", func(t *testing.T) {
		err := filepath.Walk(rootDir, func(path string, info os.FileInfo, err error) error {
			if err != nil || info.IsDir() || !strings.HasSuffix(path, ".go") {
				return nil
			}
			rel, relErr := filepath.Rel(rootDir, path)
			if relErr != nil {
				return nil
			}
			rel = filepath.ToSlash(rel)
			if strings.HasPrefix(rel, "tests") || strings.HasPrefix(rel, "vendor") || strings.HasPrefix(rel, ".git") {
				return nil
			}
			content, readErr := os.ReadFile(path)
			if readErr != nil {
				return readErr
			}
			str := string(content)
			if strings.Contains(str, "//"+"nolint:depguard") || strings.Contains(str, "/*"+"nolint:depguard") {
				t.Errorf("[BARRERA 6] Directiva anti-evasión detectada en %s", rel)
			}
			return nil
		})
		if err != nil {
			t.Fatalf("Error en barrera anti-evasión: %v", err)
		}
	})
}
