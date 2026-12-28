// want: hangs

package main

import (
	"context"
	"os"
	"os/exec"
	"os/signal"
	"syscall"
)

type appCtx struct {
	context.Context
	name string
}

func main() {
	sig := make(chan os.Signal, 1)
	signal.Notify(sig, syscall.SIGTERM)
	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()
	<-sig
	exec.CommandContext(appCtx{ctx, "x"}, "sleep", "60").Run()
}
