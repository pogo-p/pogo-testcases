// want: exits

package main

import (
	"context"
	"io"
	"log"
	"os"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	var err error
	d := make(chan int)
	defer func() {
		if err != nil {
			log.Print(err)
		}
	}()
	if len(os.Args) > 5 {
		err = io.EOF
	}
	go func() { <-ctx.Done(); close(d) }()
	if err == nil {
		<-d
	}
}
