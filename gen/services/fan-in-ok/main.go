// want: exits

// fan-in-ok collects a closing report from two exchanges.
//
// Correct: as many receives as sends.
package main

import (
	"context"
	"log"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM, syscall.SIGINT)
	defer stop()
	names := []string{"okx", "binance"}
	reports := make(chan string)
	for _, name := range names {
		go func() {
			<-ctx.Done()
			reports <- name + " closed"
		}()
	}
	for range names {
		log.Print(<-reports)
	}
}
