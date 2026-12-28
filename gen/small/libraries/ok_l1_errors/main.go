// want: exits

package main

import (
	"context"
	"errors"
	"os"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	err := errors.Join(isE{}, os.ErrNotExist)
	<-ctx.Done()
	if errors.Is(err, os.ErrNotExist) {
		return
	}
	select {}
}

type isE struct{}

func (isE) Error() string { return "" }
