// want: hangs

package main

import (
	"context"
	"io/fs"
	"os/signal"
	"path/filepath"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	<-ctx.Done()
	filepath.WalkDir(".", func(string, fs.DirEntry, error) error { select {} })
}
