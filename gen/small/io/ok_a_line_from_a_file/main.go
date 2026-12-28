// want: exits

package main

import (
	"bufio"
	"context"
	"os"
	"os/signal"
	"syscall"
)

type stuck struct{}

func (stuck) Read([]byte) (int, error) { select {} }

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	f, _ := os.Open("x")
	<-ctx.Done()
	s := bufio.NewScanner(f)
	for s.Scan() {
	}
}
