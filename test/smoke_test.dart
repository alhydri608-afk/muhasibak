import 'package:flutter_test/flutter_test.dart';
import 'package:mahaseb_app/main.dart';
void main(){testWidgets('app starts',(tester)async{await tester.pumpWidget(const MahasebApp());expect(find.text('محاسبك'),findsWidgets);});}
