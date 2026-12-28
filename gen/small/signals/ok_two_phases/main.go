// want: exits

package main

import (
	"os"
	"os/signal"
	"syscall"
)

func main() {
	c := make(chan os.Signal, 1)
	signal.Notify(c, syscall.SIGTERM)
	quit, done := make(chan int), make(chan int)
	go func() { <-quit; close(done) }()
	<-c
	close(quit)
	<-done
}
