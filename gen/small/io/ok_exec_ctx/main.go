// want: exits

package main

import (
	"context"
	"os/exec"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	cmd := exec.CommandContext(ctx, "sleep", "1000")
	_ = cmd.Run()
	<-ctx.Done()
}
