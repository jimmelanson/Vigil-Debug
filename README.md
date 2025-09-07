# NAME

Vigil::Debug - A utility to help with code and logic debugging, without having to add and remove print statements all the time.

# SYNOPSIS

>     EXAMPLE 1.
>     #!/user/bin/perl
>         
>     use Vigil::Debug;
>     our $debug = Vigil::Debug->new(on => 1, print => 1);
>     $debug->set_logfile('/path/to/file.log');
>         
>     $debug->('I am at the starting point.');
>     #Prints to browser: N/A:Line N/A: I am at the starting point.
>         
>     my $somevar = 100_000;
>     my $userentered = 49_999;
>     $debug->("Balance of $somevar minus $userentered is: " . ($somevar - $userentered) );
>     #Prints to browser: N/A:Line N/A: Balance of 100_000 minus 49_999 is: 50_001
>
>     $debug->('debug entry 1', 'Group 1');
>     #Prints to browser: N/A:Line N/A: debug entry 1
>         
>     $debug->('debug entry 2', 'Group 1');
>     #Prints to browser: N/A:Line N/A: debug entry 1
>         
>     $debug->('debug entry 3', 'Group 1');
>     #Prints to browser: N/A:Line N/A: debug entry 1
>         
>     $debug->('A debug statement with file and line', undef, __FILE__, __LINE__);
>     #Prints to browser: yourFileName.pl:123: A debug statement with file and line
>         
>     my $add_value = 25;
>     $debug->("A debug statement with group, file, and line with added value $add_value", 'Group 2', __FILE__, __LINE__);
>     #Prints to browser: yourFileName.pl:127: A debug statement with group, file, and line with added value 25
>         
>     print "Now that the program is exiting, all of the object debug data will be printed to the log file specified.\n";
>     exit;
>         

This is what would now be printed to the logfile:

    General:N/A:Line N/A: I am at the starting point.
    General:N/A:Line N/A: Balance of 100_000 minus 49_999 is: 50_001
    General:yourFileName.pl:123: A debug statement with file and line
    Group 1:N/A:Line N/A: debug entry 1
    Group 1:N/A:Line N/A: debug entry 1
    Group 1:N/A:Line N/A: debug entry 1
    Group 2:yourFileName.pl:127: A debug statement with group, file, and line with added value 25

# DESCRIPTION

This Perl module was developed to help with debugging during development and beta testing. This
allows you to pepper your script with debugging statements, then turn them on or off in one place.
You don't need to keep adding and removing, or commenting and uncommenting print statements.

This will allow you to immediately print your debug statements to the screen live, or you can save
the print statements to be printed to a log file when the module goes out of scope (program ends).

You also have the option of accessing the debug statements and processing them yourself with the
several object methods.

## CLASS METHODS

- my $obj = Vigil::Debug->new(on => 1, print => 1);

    Instantiates an instance of the object. The arguments that can be passed are "on" and "print."

    If "on" is set to 1, then debugging will occur. Otherwise, the object methods will not do anything.

    You can also turn this on and off respectively with the object methods `$obj->on(1);` or `$obj->on(0);`

    If "print" is set to 1, then the debugging statements will be printed straight to the browser. You
    will need to make sure that proper content-type headers have been set, or that you have called the
    class method SafeDebug::fatal\_to\_browser; first.

    You can also turn this on and off respecively with the object methods `$obj->print(1);` or `$obj->print(0);`

- Vigil::Debug::fatal\_to\_browser;

    This is best used inside a `BEGIN{}` block at the top of any required file, or in your main file is the
    `BEGIN{}` block is physically after the `use SafeDebug` statement.

            /main.pl
            #!/usr/bin/perl
            
            use Vigil::Debug;
            
            BEGIN {
                    Vigil::Debug::fatal_to_browser;
            }
            

    ...OR...

            /main.pl
            #!/usr/bin/perl
            
            use Vigil::Debug;
            require 'somefile.lib';
            
            /somefile.lib
            BEGIN {
                    Vigil::Debug::fatal_to_browser;
            }

    This second option is ideal if you want some code to run BEFORE you get to the code held inside this library.

## OBJECT METHODS

- $obj->on( BOOLEAN, LIST\_OF\_GROUPS )

    Turn debugging on: `$obj->on(1);`

    Turn debuggin off: `$obj->on(0);`

    The default is off (no printing to screen).

- $obj->print( boolean );

    Turning the print on will cause the debug message to be immediately printed to the screen. You will need to make sure headers have already been printed OR that you call the class method Vigil::Debug::fatal\_to\_browser first.

    Turn print to screen on: `$obj->print(1);`

    Turn print to screen off: `$obj->print(0);`

    Default is off.

    This also allows you to specify specific groups that will be printed, rather than printing out every debug statement in your program. You can specify as many group names as you need to.

        $obj->on(1, 'Group A', 'Group B', 'Group Nth' );

    To reset the print so that all instances are printed to the screen, simply call the method with no group name arguments.

        $obj->on(1);

    _NOTE: This not only also affects printing to the screen when the debug() method is called, it also affects `$obj->print_all_messages` and logging._

- $obj->debug($message, $groupname, \_\_FILE\_\_, \_\_LINE\_\_);

    This is the main reporting method of the module. Pepper this wherever you want to and then leave it there. Whenever activated, it will always report the message, name of the file it is physically in, and the line of the file it is physically typed on.

    - $message

        The message to log or print.

    - $groupname

        Optional group name for categorizing messages (default: 'General') when reviewing the printed log.

    - $filename

        Optional filename in which the instance of the method is physically located (default: 'N/A').

    - $line

        Optional line number on which the instance of the method is physically located (default: 'N/A').

    I strongly urge you to use a group name, and always include \_\_FILE\_\_ and \_\_LINE\_\_. These really do help with debugging. If you don't want to include a group name, you can call the method thus:

        $obj->debug('Your debug message here', undef, __FILE__, __LINE__);
            

    ...or...

        $obj->('Your debug message here', undef, __FILE__, __LINE__);
            

- $obj->($message, $groupname, $filename, $line)

    This object overloads the `()` operator, which internally calls the `debug()` method. 

    This allows you to call:

        $obj->('This is a debug message', 'Group name', __FILE__, __LINE__);

    as a shorthand for:

        $obj->debug('This is a debug message', 'Group name', __FILE__, __LINE__);

- $obj->print\_all\_messages

    This will sort the messages in the order they were recorded, then print them to the screen sorted by Group name, file name, then line number.

- $obj->dump;

        print $obj->dump;
            

    This will print the contents of the object to the screen using `Data::Dumper`.

- $obj->set\_logfile('/path/to/file.log');

    If you specify a logfile and the debug is turned on, then when the object goes out of scope (program ends) the contents of the object will be written to the specified file.

    If the logfile extension is `.json`, then the contents will be written in JSON format.

- my @debug\_keys = $obj->get\_keys;

    This returns all the keys used by the object for storing debug info.

- my $hash\_ref = $obj->get\_hash;

    Returns a reference to a hash of the contents of the object memory.

    This will return a reference to a hash so that you can go through values in the different debug messages.

    You can then access the data like this:

            $hashref->{$keyname}{message}         #The user message that was passed to the method.

            $hashref->{$keyname}{package}         #The package executing the code that called this method - it will typically be "main"

            $hashref->{$keyname}{sub}             #The name of the subroutine which called this method.


            $hashref->{$keyname}{filename}        #The physical file name where this method was called.

            $hashref->{$keyname}{fileline}        #The physical line of the file where this method was called.

            $hashref->{$keyname}{micro_timestamp} #The time in microseconds (needed for sorting) when this debug statement was recorded.
            
            $hashref->{$keyname}{timestamp}       #The time in seconds (less precise) when this debug statement was recorded.

- my $json = $obj->get\_json;

    This will return a "pretty" version of the contents of the object in JSON format. You can then print it to the screen or to a file to assist with debugging.

        my $json_content = $obj->get_json;
        print $json_content;

    ...or...

        print $obj->get_json;

## Local Installation

If your host does not allow you to install from CPAN, then you can install this module locally two ways:

- Same Directory

    In the same directory as your script, create a subdirectory called "Vigil". Then add these two lines, in this order, to your script:

            use lib '.';           # Add current directory to @INC
            use Vigil::Debug;      # Now Perl can find the module in the same dir
            
            #Then call it as normal:
            my $debug = Vigil::Debug->new;

- In a different directory

    First, create a subdirectory called "Vigil" then add it to `@INC` array through a `BEGIN{}` block in your script:

            #!/usr/bin/perl
            BEGIN {
                    push(@INC, '/path/on/server/to/Vigil');
            }
            
            use Vigil::Debug;
            
            #Then call it as normal:
            my $debug = Vigil::Debug->new;

# AUTHOR

Jim Melanson (jmelanson1965@gmail.com).

License: Use it as you will, and don't pretend you wrote it - be a mensch.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING
BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND
NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM,
DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
