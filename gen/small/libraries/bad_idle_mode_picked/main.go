// want: hangs

package main

import (
	"context"
	"os"
	"os/signal"
	"syscall"
)

func mode(n int) string {
	if n > 1 {
		return "wait"
	}
	return "go"
}
func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	m := mode(len(os.Args) + 1)
	<-ctx.Done()
	if m == "wait" {
		select {}
	}
}
