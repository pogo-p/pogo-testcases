// want: exits

// Goroutines that start one another nine deep: more than the model tells apart.
package main

import (
	"os"
	"os/signal"
	"syscall"
	"time"
)

func main() {
	x := make(chan int, 1)
	go func() {
		go func() {
			go func() {
				go func() {
					go func() {
						go func() {
							go func() {
								go func() {
									go func() {
										x <- 1
										x <- 1
									}()
									time.Sleep(time.Second)
								}()
								time.Sleep(time.Second)
							}()
							time.Sleep(time.Second)
						}()
						time.Sleep(time.Second)
					}()
					time.Sleep(time.Second)
				}()
				time.Sleep(time.Second)
			}()
			time.Sleep(time.Second)
		}()
		time.Sleep(time.Second)
	}()
	stop := make(chan os.Signal, 1)
	signal.Notify(stop, syscall.SIGTERM)
	<-stop
}
