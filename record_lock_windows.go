package main

import (
	"os"

	"golang.org/x/sys/windows"
)

func lockScoreFile(f *os.File) (func(), error) {
	h := windows.Handle(f.Fd())
	var overlap windows.Overlapped
	if err := windows.LockFileEx(h, windows.LOCKFILE_EXCLUSIVE_LOCK, 0, 1, 0, &overlap); err != nil {
		return nil, err
	}
	return func() { _ = windows.UnlockFileEx(h, 0, 1, 0, &overlap) }, nil
}
