// want: exits

package main

import (
	"bufio"
	"context"
	"os/signal"
	"strings"
	"syscall"
)

type stuck struct{}

func (stuck) Read([]byte) (int, error) { select {} }

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	<-ctx.Done()
	bufio.NewReader(strings.NewReader("x")).ReadString(10)
}
