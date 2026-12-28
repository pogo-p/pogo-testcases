// want: exits

package main

import (
	"context"
	"errors"
	"log"
	"os"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	type N interface{ Name() string }
	type R interface{ Get() []N }
	var r R
	ns := []N{}
	if len(os.Args) > 5 {
		ns = r.Get()
	}
	c := make(chan error, len(ns))
	for _, n := range ns {
		go func(n N) { log.Println(n.Name()); c <- nil }(n)
	}
	var all error
	for range ns {
		if err := <-c; err != nil {
			all = errors.Join(all, err)
		}
	}
	_ = all
	<-ctx.Done()
}
