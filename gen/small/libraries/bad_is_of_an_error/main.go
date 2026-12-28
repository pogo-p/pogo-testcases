// want: hangs

package main

import (
	"context"
	"errors"
	"os"
	"os/signal"
	"syscall"
)

var few = len(os.Args) < 5

type e struct{}

func (e) Error() string { return "" }
func (e) Is(error) bool { select {} }
func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	<-ctx.Done()
	_ = errors.Is(e{}, os.ErrNotExist)
}
