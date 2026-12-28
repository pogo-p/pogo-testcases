// want: hangs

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
	signal.Stop(sig)
	signal.Ignore(syscall.SIGTERM)
	_ = context.Background()
	<-sig
}
