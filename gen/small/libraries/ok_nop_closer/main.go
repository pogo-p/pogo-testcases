// want: exits

package main

import (
	"context"
	"io"
	"os/signal"
	"syscall"
)

type quick struct{}

func (quick) Read([]byte) (int, error) { return 0, io.EOF }

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	body := io.NopCloser(quick{})
	<-ctx.Done()
	_, _ = body.Read(nil)
}
