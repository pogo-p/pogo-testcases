// want: hangs

package main

import (
	"context"
	"os/exec"
	"os/signal"
	"syscall"
)

type stuck struct{}

func (stuck) Read([]byte) (int, error) { select {} }

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	_ = exec.Command("true").Run()
	<-ctx.Done()
	select {}
}
