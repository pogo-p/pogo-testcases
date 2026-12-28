// want: exits

package main

import (
	"context"
	"io"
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
	<-ctx.Done()
	//pogo:returns a file is always piped in
	io.ReadAll(os.Stdin)
}
