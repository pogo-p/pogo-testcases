// want: hangs

package main

import (
	"errors"
	"os"
	"os/signal"
	"syscall"
)

var errStop = errors.New("stop")

func work() (err error) {
	defer func() {
		if e, ok := recover().(error); ok {
			err = e
		}
	}()
	panic(errStop)
}

func main() {
	sig := make(chan os.Signal, 1)
	signal.Notify(sig, syscall.SIGTERM)
	<-sig
	if work() != nil {
		select {}
	}
}
