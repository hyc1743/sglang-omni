package main

import (
	"os"
	"path/filepath"
	"testing"
)

func TestResolvePortablePaths(t *testing.T) {
	t.Run("disabled without marker", func(t *testing.T) {
		dir := t.TempDir()
		if _, ok := resolvePortablePaths(filepath.Join(dir, "Voxt.exe")); ok {
			t.Fatal("expected portable mode to be disabled without marker")
		}
	})

	for _, marker := range []string{"portable.txt", "portable"} {
		t.Run("enabled by "+marker, func(t *testing.T) {
			dir := t.TempDir()
			if err := os.WriteFile(filepath.Join(dir, marker), nil, 0o644); err != nil {
				t.Fatal(err)
			}
			got, ok := resolvePortablePaths(filepath.Join(dir, "Voxt.exe"))
			if !ok {
				t.Fatalf("expected portable mode with %s", marker)
			}
			wantRoot := filepath.Join(dir, "data")
			if got.userData != wantRoot {
				t.Errorf("userData = %q, want %q", got.userData, wantRoot)
			}
			if got.logs != filepath.Join(wantRoot, "logs") {
				t.Errorf("logs = %q, want %q", got.logs, filepath.Join(wantRoot, "logs"))
			}
			if got.cache != filepath.Join(wantRoot, "cache") {
				t.Errorf("cache = %q, want %q", got.cache, filepath.Join(wantRoot, "cache"))
			}
			if got.family != filepath.Join(wantRoot, "family") {
				t.Errorf("family = %q, want %q", got.family, filepath.Join(wantRoot, "family"))
			}
		})
	}

	t.Run("ignored inside go-build directory", func(t *testing.T) {
		dir := filepath.Join(t.TempDir(), "go-build12345", "b001")
		if err := os.MkdirAll(dir, 0o755); err != nil {
			t.Fatal(err)
		}
		if err := os.WriteFile(filepath.Join(dir, "portable.txt"), nil, 0o644); err != nil {
			t.Fatal(err)
		}
		if _, ok := resolvePortablePaths(filepath.Join(dir, "Voxt.exe")); ok {
			t.Fatal("expected portable mode to be ignored inside go-build directory")
		}
	})
}
