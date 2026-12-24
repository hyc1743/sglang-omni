package main

import (
	"os"
	"path/filepath"
	"strings"
)

// portableFamilyDir overrides the ActNow family directory when running in
// portable mode, keeping all state next to the executable.
var portableFamilyDir string

var portableMarkers = []string{"portable.txt", "portable"}

type portablePaths struct {
	userData string
	logs     string
	cache    string
	family   string
}

// resolvePortablePaths enables portable mode when a portable.txt or portable
// marker sits beside the running executable (outside temporary go-build dirs).
func resolvePortablePaths(exe string) (portablePaths, bool) {
	if real, err := filepath.EvalSymlinks(exe); err == nil {
		exe = real
	}
	dir := filepath.Dir(exe)
	for d, i := dir, 0; i < 3; d, i = filepath.Dir(d), i+1 {
		if strings.HasPrefix(filepath.Base(d), "go-build") {
			return portablePaths{}, false
		}
	}
	for _, name := range portableMarkers {
		if _, err := os.Stat(filepath.Join(dir, name)); err == nil {
			root := filepath.Join(dir, "data")
			return portablePaths{
				userData: root,
				logs:     filepath.Join(root, "logs"),
				cache:    filepath.Join(root, "cache"),
				family:   filepath.Join(root, "family"),
			}, true
		}
	}
	return portablePaths{}, false
}
