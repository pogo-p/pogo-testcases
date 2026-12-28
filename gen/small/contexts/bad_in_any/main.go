// want: hangs

package main

import (
	"context"
	"os"
	"os/exec"
	"os/signal"
	"syscall"
)

func run(v any) { exec.CommandContext(v.(context.Context), "sleep", "60").Run() }

func main() {
	sig := make(chan os.Signal, 1)
	signal.Notify(sig, syscall.SIGTERM)
	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()
	<-sig
	run(ctx)
}
