import 'package:ai_chatbot/loginscreen/login_screen.dart';
import 'package:ai_chatbot/loginscreen/signup_screen.dart';
import 'package:flutter/material.dart';
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xff000000),
      body: SingleChildScrollView(
        child: Column(
          children: [
            SizedBox(height: 80,),
            Center(child: Image.asset("assets/img/logo.png",width: 154,height: 184,)),
            SizedBox(height: 20,),
            Center(child: Image.asset("assets/img/text.png",width: 382,height: 128,)),
            SizedBox(height: 60,),
            GestureDetector(
              onTap: (){
                Navigator.push(context, MaterialPageRoute(builder: (_)=>LoginScreen()));
              },
              child: Container(
                width: 340,
                height: 64,
                decoration: BoxDecoration(
                  color: Color(0xff1b1e1f),
                  borderRadius: BorderRadius.circular(32),
                ),
                child: Center(
                  child:
                  Text(" Log in ",
                    style:
                    TextStyle(
                        color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 18
        
        
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(height: 30,),
            GestureDetector(
              onTap: (){
                Navigator.push(context, MaterialPageRoute(builder: (_)=> SignupScreen()));
              },
              child: Container(
                width: 340,
                height: 64,
                decoration: BoxDecoration(
                  color: Color(0xff1b1e1f),
                  borderRadius: BorderRadius.circular(32),
                ),
                child: Center(
                  child:
                  Text(" SignUp ",
                    style:
                    TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 18
        
        
                    ),
                  ),
                ),
              ),
            )
        
        
          ],
        ),
      ),
    );
  }
}
