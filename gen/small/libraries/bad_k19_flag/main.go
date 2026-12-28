// want: hangs

package main

import (
	"context"
	"flag"
	"os"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	flag.Func("x", "", func(string) error { select {} })
	os.Args = []string{"a", "-x", "1"}
	<-ctx.Done()
	flag.Parse()
}
