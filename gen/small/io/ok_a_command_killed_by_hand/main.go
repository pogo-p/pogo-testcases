// want: exits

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
	c := exec.Command("sleep", "9")
	if c.Start() != nil {
		return
	}
	go func() { <-ctx.Done(); c.Process.Kill() }()
	_ = c.Wait()
}
