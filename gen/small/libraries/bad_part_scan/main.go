// want: hangs

package main

import (
	"fmt"
	"os"
	"os/signal"
	"syscall"
)

var n int

func main() {
	sig := make(chan os.Signal, 1)
	signal.Notify(sig, syscall.SIGTERM)
	adone, bdone := make(chan struct{}), make(chan struct{})
	go func() {
		defer close(adone)
		<-bdone
		if n != 0 {
			select {}
		}
	}()
	go func() {
		defer close(bdone)
		fmt.Sscan("7", &n)
	}()
	<-sig
	<-adone
}
