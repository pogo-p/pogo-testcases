// want: hangs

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
	<-ctx.Done()
	_ = errors.Is(isE{}, os.ErrNotExist)
}

type isE struct{}

func (isE) Error() string { return "" }
func (isE) Is(error) bool { select {} }
