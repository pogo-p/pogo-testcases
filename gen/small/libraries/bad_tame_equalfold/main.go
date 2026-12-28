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
	s := os.Args[0]
	<-ctx.Done()
	for {
		if strings.EqualFold(s, "ready") {
			break
		}
		time.Sleep(time.Millisecond)
	}
}
