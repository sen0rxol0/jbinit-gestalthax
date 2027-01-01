#include <stdio.h>
#include <fcntl.h>
#include <errno.h>
#include <arpa/inet.h>
#include <sys/socket.h>
#include <unistd.h>
#include <stdlib.h>
#include <stdarg.h>
#include <string.h>
#include <termios.h>
#include <sys/clonefile.h>
#include <sys/types.h>
#include <sys/stat.h>
#include <dirent.h>
#include <mach/mach.h>
#include <spawn.h>
#import <Foundation/Foundation.h>

typedef void *posix_spawnattr_t;
typedef void *posix_spawn_file_actions_t;
int posix_spawnp(pid_t *, const char *,const posix_spawn_file_actions_t *,const posix_spawnattr_t *,char *const __argv[],char *const __envp[]);

int run(const char *cmd, char * const *args)
{
    int pid = 0;
    int retval = 0;
    char printbuf[0x1000] = {};

    for (char * const *a = args; *a; a++) {
        size_t csize = strlen(printbuf);
        if (csize >= sizeof(printbuf)) break;
        snprintf(printbuf+csize,sizeof(printbuf)-csize, "%s ",*a);
    }

    char *envp[] = {"PATH=/jbin:/jbin/bin:/jbin/usr/bin:/jbin/usr/sbin:$PATH","DYLD_LIBRARY_PATH=/usr/lib:/jbin/usr/lib:",NULL};

    retval = posix_spawnp(&pid, cmd, NULL, NULL, args, envp);
    printf("Spawning: %s (posix_spawn returned: %d)\n",printbuf,retval);
    {
        int pidret = 0;
        printf("waiting for '%s' to finish...\n",printbuf);
        retval = waitpid(pid, &pidret, 0);
        printf("waitpid for '%s' returned: %d\n",printbuf,retval);
        return pidret;
    }
    return retval;
}

int jbloader_main(int argc, char **argv) {    
    setvbuf(stdout, NULL, _IONBF, 0);
    printf("jbloader initiated\n");

    char *patcher_args[] = {"/jbin/gestaltpatcher",NULL};
    run(patcher_args[0],patcher_args);

    //pthread_t loader_thread, ssh_thread, launch_daemons_thread;
    //pthread_create(&loader_thread, NULL, enable_loader, NULL);
    //pthread_create(&ssh_thread, NULL, enable_ssh, NULL);
    //pthread_create(&launch_daemons_thread, NULL, launch_daemons, NULL);
    //pthread_join(loader_thread, NULL);
    //pthread_join(ssh_thread, NULL);
    //pthread_join(launch_daemons_thread, NULL);

    printf("jbloader finished\n");
    return 0;
}

int main(int argc, char **argv)
{
    if (getpid() == 1) {
          struct stat statbuf;
      {
        int err = 0;
        if ((err = stat("/sbin/launchd", &statbuf))) {
          printf("stat /sbin/launchd FAILED with err=%d!\n",err);
          spin();
        }else{
          puts("stat /sbin/launchd OK");
        }
      }
      
    //  puts("Closing console, goodbye!");
    //  /*
    //    Launchd doesn't like it when the console is open already!
    //  */
    //  for (size_t i = 0; i < 10; i++) {
    //    close(i);
    //  }
    
      char *launchd_envp[] = {"DYLD_INSERT_LIBRARIES=/jbin/jb.dylib", NULL};
      char *launchd_argv[] = {"/sbin/launchd", NULL};
      int ret = execve(launchd_argv[0], launchd_argv, launchd_envp);
    //  fprintf(stderr, "execve FAILED with ret=%d\n", ret);
    //  spin();
      return -1;
    } else {
        return jbloader_main(argc, argv);
    }
}
