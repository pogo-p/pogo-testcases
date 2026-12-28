// want: hangs

package main

import (
	"context"
	"os"
	"os/signal"
	"strings"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	s := os.Args[0] + "x"
	<-ctx.Done()
	for strings.HasSuffix(s, "x") {
		time.Sleep(time.Millisecond)
	}
}
