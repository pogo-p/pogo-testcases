// want: exits

package main

import (
	"context"
	"os"
	"os/signal"
	"syscall"
	"time"
)

func try() bool { _, err := os.ReadFile(os.Args[0]); return err == nil }

func fetch(ctx context.Context) error {
	_, err := os.ReadFile(os.Args[0])
	if err != nil {
		return err
	}
	return ctx.Err()
}

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	for {
		time.Sleep(time.Second)
		if ctx.Err() != nil {
			return
		}
		if !try() {
			continue
		}
	}
}
