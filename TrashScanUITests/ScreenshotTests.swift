//
//  ScreenshotTests.swift
//  TrashScanUITests
//
//  Created by Max Maton on 24/09/2025.
//

import XCTest

final class ScreenshotTests: XCTestCase {
    override func setUpWithError() throws {
        // Put setup code here. This method is called before the invocation of each test method in the class.

        // In UI tests it is usually best to stop immediately when a failure occurs.
        continueAfterFailure = false

        // In UI tests it’s important to set the initial state - such as interface orientation - required for your tests before they run. The setUp method is a good place to do this.
    }

    override func tearDownWithError() throws {
        // Put teardown code here. This method is called after the invocation of each test method in the class.
    }

    func testExample() throws {
        // UI tests must launch the application that they test.
        let app = XCUIApplication()
        app.launch()
        
        app.activate()
        takeScreenshot(name: "Home")
        
        app.buttons["learn more about ScanYourTrash"].firstMatch.tap()
        takeScreenshot(name: "About")

        app/*@START_MENU_TOKEN@*/.buttons["Back"]/*[[".navigationBars",".buttons",".buttons[\"Back\"]"],[[[-1,2],[-1,0,1]],[[-1,2],[-1,1]]],[0]]@END_MENU_TOKEN@*/.firstMatch.tap()
        app/*@START_MENU_TOKEN@*/.buttons["scan trash"]/*[[".buttons.containing(.staticText, identifier: \"scan trash\")",".otherElements.buttons[\"scan trash\"]",".buttons[\"scan trash\"]"],[[[-1,2],[-1,1],[-1,0]]],[0]]@END_MENU_TOKEN@*/.firstMatch.tap()
        takeScreenshot(name: "CameraConsent")
        /*
        
        waitAndTap(element: app.buttons["yes"])
        takeScreenshot(name: "Scanner")
        
        app/*@START_MENU_TOKEN@*/.buttons["Record"]/*[[".otherElements.buttons[\"Record\"]",".buttons[\"Record\"]"],[[[-1,1],[-1,0]]],[0]]@END_MENU_TOKEN@*/.firstMatch.tap()
        takeScreenshot(name: "Preview")
        
        waitAndTap(element: app.buttons["retake video"])
        takeScreenshot(name: "Warning")
        
        waitAndTap(element: app.buttons["submit scan"])
        
        app/*@START_MENU_TOKEN@*/.buttons["next"]/*[[".buttons.containing(.staticText, identifier: \"next\")",".otherElements.buttons[\"next\"]",".buttons[\"next\"]"],[[[-1,2],[-1,1],[-1,0]]],[0]]@END_MENU_TOKEN@*/.firstMatch.tap()
        takeScreenshot(name: "TakePhoto")
        
        app.buttons["there is no recycling logo"].firstMatch.tap()
        takeScreenshot(name: "RecyclingCode-keyboard")
        
        let codeField = app.textFields["42"]
        waitAndTap(element: codeField)
        codeField.firstMatch.typeText("8")
        takeScreenshot(name: "RecyclingCode+keyboard")
        
        codeField.firstMatch.typeText("\n")
        
        app.buttons["continue"].firstMatch.tap()
        takeScreenshot(name: "Review")
        
        app.buttons["continue"].firstMatch.tap()
        app/*@START_MENU_TOKEN@*/.switches["0"]/*[[".otherElements.switches[\"0\"]",".switches",".switches[\"0\"]"],[[[-1,2],[-1,1],[-1,0]]],[0]]@END_MENU_TOKEN@*/.firstMatch.tap()
        takeScreenshot(name: "Consent")
        
        app/*@START_MENU_TOKEN@*/.buttons["continue"]/*[[".buttons.containing(.staticText, identifier: \"continue\")",".otherElements.buttons[\"continue\"]",".buttons[\"continue\"]"],[[[-1,2],[-1,1],[-1,0]]],[0]]@END_MENU_TOKEN@*/.firstMatch.tap()
        takeScreenshot(name: "Upload")*/
    }
    
    func takeScreenshot(name: String)
    {
        let screenshot = XCUIScreen.main.screenshot()
        
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
    
    func waitAndTap(element: XCUIElement) {
        let exists = NSPredicate(format: "exists == 1")
        expectation(for: exists, evaluatedWith: element, handler: nil)
        waitForExpectations(timeout: 10)
        
        element.firstMatch.tap()
    }
}
