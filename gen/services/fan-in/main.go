// want: hangs

// fan-in collects a closing report from five exchanges.
//
// Bug: the buffer holds four, and nothing reads it before every exchange has sent.
package main

import (
	"context"
	"log"
	"os/signal"
	"sync"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM, syscall.SIGINT)
	defer stop()
	reports := make(chan string, 4)
	var wg sync.WaitGroup
	for _, name := range []string{"okx", "binance", "bybit", "hyperliquid", "deribit"} {
		wg.Go(func() {
			<-ctx.Done()
			reports <- name + " closed"
		})
	}
	wg.Wait()
	close(reports)
	for r := range reports {
		log.Print(r)
	}
}
