// want: hangs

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
	cmd := exec.Command("sleep", "1000")
	if cmd.Start() != nil {
		return
	}
	<-ctx.Done()
	defer cmd.Process.Kill()
	_ = cmd.Wait()
}
