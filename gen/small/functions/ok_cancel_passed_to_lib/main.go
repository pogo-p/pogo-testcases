// want: exits

package main

import (
	"context"
	"os/exec"
	"os/signal"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	a, x := context.WithCancel(context.Background())
	d := make(chan int)
	go func() { _ = exec.CommandContext(a, "sleep", "100").Run(); close(d) }()
	time.Sleep(20 * time.Millisecond)
	<-ctx.Done()
	x()
	<-d
}
