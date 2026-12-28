// want: exits

package main

import (
	"context"
	"os/signal"
	"syscall"
	"time"
)

var zone = must(time.LoadLocation("Asia/Singapore"))

func must(l *time.Location, err error) *time.Location {
	if err != nil {
		panic(err)
	}
	return l
}

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	<-ctx.Done()
	println(time.Now().In(zone).String())
}
