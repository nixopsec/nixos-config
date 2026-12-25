package main

// Added by the Nix package. NixOS has no /usr/bin/qemu-* or /usr/bin/ssh, and
// Cage (like the Lima it embeds) looks these up on PATH. Rather than wrap the
// binary in a shell script, which install-cli symlinks and self re-execs would
// bypass, the store paths are linked in with -X and added to PATH here, before
// main runs. Each entry is added once, so nested Cage processes don't grow
// PATH.

import (
	"os"
	"path/filepath"
	"strings"
)

var (
	// Searched before the caller's PATH: the QEMU whose firmware Lima uses,
	// and the OpenSSH client Lima drives.
	nixRuntimePrefix string
	// Searched after it: optional desktop helpers the user may already have.
	nixRuntimeSuffix string
	// QEMU_SYSTEM_<ARCH> name and value; an explicit setting from the caller wins.
	nixQemuSystemVar string
	nixQemuSystem    string
)

func init() {
	var entries []string
	seen := map[string]bool{}
	// The same binary goes, gzipped, into the SSH cloud kit, where the store
	// paths don't exist: only add what is there.
	add := func(list string, mustExist bool) {
		for _, dir := range filepath.SplitList(list) {
			if dir == "" || seen[dir] {
				continue
			}
			if mustExist {
				if st, err := os.Stat(dir); err != nil || !st.IsDir() {
					continue
				}
			}
			seen[dir] = true
			entries = append(entries, dir)
		}
	}
	add(nixRuntimePrefix, true)
	add(os.Getenv("PATH"), false)
	add(nixRuntimeSuffix, true)
	if len(entries) > 0 {
		os.Setenv("PATH", strings.Join(entries, string(os.PathListSeparator)))
	}
	if nixQemuSystemVar != "" && nixQemuSystem != "" && os.Getenv(nixQemuSystemVar) == "" {
		if _, err := os.Stat(nixQemuSystem); err == nil {
			os.Setenv(nixQemuSystemVar, nixQemuSystem)
		}
	}
}
