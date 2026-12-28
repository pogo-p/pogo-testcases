// want: hangs, rarely

package main

import (
	"context"
	"os"
	"os/signal"
	"syscall"
)

func main() {
	sig := make(chan os.Signal, 1)
	signal.Notify(sig, syscall.SIGTERM)
	go func() { <-sig }()
	<-sig
	context.Background()
	_ = context.Background()
}
