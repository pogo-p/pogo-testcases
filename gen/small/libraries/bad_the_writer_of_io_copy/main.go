// want: hangs

package main

import (
	"context"
	"io"
	"os"
	"os/signal"
	"strings"
	"syscall"
)

var few = len(os.Args) < 5

type w struct{}

func (w) Write(p []byte) (int, error) { select {} }
func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	<-ctx.Done()
	_, _ = io.Copy(w{}, strings.NewReader("x"))
}
